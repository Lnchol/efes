mod assist;
mod freshness;
mod scan;
use scan::Entry;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    env, fs,
    io::Write,
    path::{Path, PathBuf},
};
type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;
#[derive(Default, Serialize, Deserialize)]
struct Map {
    schema: u8,
    root: String,
    day: String,
    files: BTreeMap<String, Entry>,
    directories: Vec<String>,
    stamp: freshness::Stamp,
}
fn allowed(name: &str) -> bool {
    let n = name.to_ascii_lowercase();
    !n.starts_with('.')
        && !matches!(
            n.as_str(),
            "target"
                | "node_modules"
                | "build"
                | "dist"
                | "vendor"
                | "out"
                | "checkpoints"
                | "venv"
                | "__pycache__"
                | "coverage"
                | "bin"
                | "obj"
                | "deriveddata"
                | "pods"
                | "secrets"
                | "id_rsa"
                | "id_ed25519"
        )
        && !["credential", "password", "secret.", "secrets."]
            .iter()
            .any(|s| n.contains(s))
        && ![
            ".key",
            ".pem",
            ".pfx",
            ".p12",
            ".log",
            ".local.json",
            ".keystore",
            ".der",
            ".env",
            ".mobileprovision",
        ]
        .iter()
        .any(|s| n.ends_with(s))
}
fn link(m: &fs::Metadata) -> bool {
    #[cfg(windows)]
    {
        use std::os::windows::fs::MetadataExt;
        m.file_attributes() & 0x400 != 0
    }
    #[cfg(not(windows))]
    {
        m.is_symlink()
    }
}
fn read(root: &Path, p: &str) -> Option<String> {
    let mut file = root.to_owned();
    let mut parts = p.split('/').peekable();
    while let Some(part) = parts.next() {
        if !allowed(part) || part.contains(['\\', ':']) || part.is_empty() {
            return None;
        }
        file.push(part);
        let meta = fs::symlink_metadata(&file).ok()?;
        if link(&meta) || (parts.peek().is_none() && (!meta.is_file() || meta.len() > 2_000_000)) {
            return None;
        }
    }
    read_text(&file)
}
fn read_text(file: &Path) -> Option<String> {
    use std::io::Read;
    let mut t = String::new();
    fs::File::open(file)
        .ok()?
        .take(2_000_001)
        .read_to_string(&mut t)
        .ok()?;
    if t.len() > 2_000_000 {
        return None;
    }
    (!t.contains('\0')).then_some(t)
}
fn digest(s: &str) -> String {
    blake3::hash(s.as_bytes()).to_hex().to_string()
}
fn is_retryable_rename_error(err: &std::io::Error) -> bool {
    if err.kind() == std::io::ErrorKind::PermissionDenied {
        return true;
    }
    #[cfg(windows)]
    {
        matches!(err.raw_os_error(), Some(5 | 32 | 33))
    }
    #[cfg(not(windows))]
    {
        false
    }
}
fn refresh(root: &Path, old: &mut Map, day: String, dir: &Path) -> Result<Value> {
    let mut map = Map {
        schema: 3,
        root: root.to_string_lossy().into(),
        day,
        ..Default::default()
    };
    let mut parsed = 0;
    let cache = dir.canonicalize()?;
    let walk = ignore::WalkBuilder::new(root)
        .add_custom_ignore_filename(".efesmapignore")
        .require_git(false)
        .parents(false)
        .follow_links(false)
        .filter_entry(move |e| {
            e.depth() == 0
                || (e.path() != cache
                    && e.file_name().to_str().is_some_and(allowed)
                    && e.metadata().is_ok_and(|m| {
                        !link(&m) && (m.is_dir() || (m.is_file() && m.len() <= 2_000_000))
                    }))
        })
        .build();
    for e in walk {
        let Ok(e) = e else { continue };
        if e.file_type().is_some_and(|t| t.is_dir()) {
            if let Some(rel) = e.path().strip_prefix(root)?.to_str() {
                map.directories.push(rel.replace('\\', "/"));
            }
            continue;
        }
        if !e.file_type().is_some_and(|t| t.is_file()) {
            continue;
        }
        let Some(p) = e
            .path()
            .strip_prefix(root)?
            .to_str()
            .map(|s| s.replace('\\', "/"))
        else {
            continue;
        };
        let Some(t) = read_text(e.path()) else {
            continue;
        };
        let h = digest(&t);
        let item = old
            .files
            .remove(&p)
            .filter(|x| x.hash == h && x.calls.is_some())
            .unwrap_or_else(|| {
                parsed += 1;
                scan::parse(&p, h, &t)
            });
        map.files.insert(p, item);
    }
    let removed = old.files.len();
    map.directories.sort_unstable();
    map.stamp = freshness::snapshot(root, &map.directories)?;
    if parsed > 0 || removed > 0 || old.day != map.day || old.stamp != map.stamp {
        let tmp = dir.join(format!("next.{}", std::process::id()));
        if tmp.try_exists()? {
            fs::remove_file(&tmp)?;
        }
        let target = dir.join("index.json");
        let write_result = (|| -> Result<()> {
            let mut f = fs::File::create_new(&tmp)?;
            f.write_all(&serde_json::to_vec(&map)?)?;
            f.sync_all()?;
            drop(f);
            for attempt in 0..5 {
                match fs::rename(&tmp, &target) {
                    Ok(()) => return Ok(()),
                    Err(err) if attempt < 4 && is_retryable_rename_error(&err) => {
                        std::thread::sleep(std::time::Duration::from_millis(15));
                    }
                    Err(err) => return Err(err.into()),
                }
            }
            Ok(())
        })();
        if write_result.is_err() {
            let _ = fs::remove_file(&tmp);
        }
        write_result?;
    }
    Ok(
        json!({"mode":"indexed","files":map.files.len(),"parsed":parsed,"removed":removed,"day":map.day}),
    )
}
fn impact(root: &Path, map: &Map, q: &str) -> Value {
    use std::collections::{HashMap, HashSet, VecDeque};
    let mut edges = HashMap::<String, Vec<(&str, usize, Option<String>, bool)>>::new();
    let mut stale = false;
    let key = |s: &str| {
        Path::new(s)
            .file_stem()
            .and_then(|n| n.to_str())
            .unwrap_or(s)
            .to_lowercase()
    };
    for (p, e) in &map.files {
        let Some(t) = read(root, p).filter(|t| digest(t) == e.hash) else {
            stale = true;
            continue;
        };
        for (i, name, owner) in scan::callers(p, &t) {
            edges.entry(name).or_default().push((p, i, owner, false));
        }
        for (i, n) in &e.links {
            edges.entry(key(n)).or_default().push((p, *i, None, true));
        }
    }
    let mut queue = VecDeque::from([key(q)]);
    let mut seen = HashSet::new();
    let mut hits = Vec::new();
    let mut truncated = false;
    'walk: while let Some(term) = queue.pop_front() {
        if !seen.insert(term.clone()) {
            continue;
        }
        if seen.len() > 32 {
            truncated = true;
            break;
        }
        for (p, i, owner, dependency) in edges.remove(&term).unwrap_or_default() {
            if hits.len() == 40 {
                truncated = true;
                break 'walk;
            }
            if dependency {
                queue.push_back(key(p))
            } else if let Some(n) = &owner {
                queue.push_back(n.to_lowercase())
            }
            let kind = if dependency {
                "possible_dependency"
            } else {
                "possible_call"
            };
            hits.push(json!({"path":p,"line":i,"owner":owner,"kind":kind,"via":term}));
        }
    }
    json!({"results":hits,"stale":stale,"truncated":truncated,"indexed":map.day,"evidence":"lexical; verify in source"})
}
fn search(root: &Path, map: &Map, q: &str, mode: &str) -> Value {
    const LIMIT: usize = 40;
    let mut buckets: [Vec<Value>; 6] = std::array::from_fn(|_| Vec::new());
    let mut overflowed = false;
    let term = q.to_lowercase();
    let mut stale = false;
    for (p, e) in &map.files {
        let mut local = Vec::new();
        if mode == "query" {
            let path = p.to_lowercase();
            if path.contains(&term) {
                let rank = if path == term {
                    0
                } else if path.rsplit('/').next() == Some(term.as_str()) {
                    2
                } else {
                    4
                };
                local.push((rank, 1, "path"));
            }
            for (i, n) in &e.symbols {
                let n = n.to_lowercase();
                if n.contains(&term) {
                    local.push((if n == term { 1 } else { 3 }, *i, "symbol"));
                }
            }
            for (i, n) in &e.links {
                if n.to_lowercase().contains(&term) {
                    local.push((5, *i, "reference"));
                }
            }
            if local.is_empty() {
                continue;
            }
        }
        let Some(t) = read(root, p).filter(|t| digest(t) == e.hash) else {
            stale = true;
            continue;
        };
        if mode == "text" {
            local.extend(
                t.lines()
                    .enumerate()
                    .filter(|(_, l)| l.to_lowercase().contains(&term))
                    .take(LIMIT + 1)
                    .map(|(i, _)| (1usize, i + 1, "text")),
            );
        }
        for (rank, i, kind) in local {
            if buckets[rank].len() >= LIMIT {
                overflowed = true;
                continue;
            }
            let owner = if kind == "symbol" {
                e.symbols.iter().rev().find(|(ln, _)| *ln == i)
            } else if kind == "path" && i <= 1 {
                None
            } else {
                e.symbols.iter().rev().find(|(ln, _)| *ln <= i)
            }
            .map(|(_, n)| n.as_str());
            buckets[rank].push(json!({"path":p,"line":i,"kind":kind,"owner":owner,"via":term}));
        }
    }
    let total: usize = buckets.iter().map(Vec::len).sum();
    let truncated = overflowed || total > LIMIT;
    let results: Vec<Value> = buckets.into_iter().flatten().take(LIMIT).collect();
    json!({"results":results,"stale":stale,"truncated":truncated,"indexed":map.day,"evidence":"lexical; verify in source"})
}
fn run() -> Result<Value> {
    let root = env::current_dir()?.canonicalize()?;
    let name = root.to_str().ok_or("invalid path")?;
    let base = env::var_os("EFESMAP_HOME")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
        .unwrap_or_else(|| {
            PathBuf::from(
                env::var_os("LOCALAPPDATA")
                    .filter(|v| !v.is_empty())
                    .or_else(|| env::var_os("HOME").filter(|v| !v.is_empty()))
                    .unwrap_or_default(),
            )
            .join(".efesmap")
        });
    if !base.is_absolute() {
        return Err("missing private cache directory".into());
    }
    let dir = base.join(digest(name));
    for path in [&base, &dir, &dir.join("index.json"), &dir.join("lock")] {
        if fs::symlink_metadata(path).is_ok_and(|m| link(&m)) {
            return Err("linked cache path; use a private directory".into());
        }
    }
    let mut args = env::args().skip(1);
    let cmd = args
        .next()
        .ok_or("expected index, daily, status, query, impact or text")?;
    let day = chrono::Local::now().format("%F").to_string();
    let write = matches!(cmd.as_str(), "index" | "daily" | "rebuild");
    let _guard = if write || matches!(cmd.as_str(), "remember" | "forget") {
        fs::create_dir_all(&dir)?;
        let f = fs::File::options()
            .create(true)
            .truncate(false)
            .write(true)
            .open(dir.join("lock"))?;
        f.try_lock()?;
        Some(f)
    } else {
        None
    };
    let old = fs::read(dir.join("index.json"))
        .ok()
        .and_then(|b| serde_json::from_slice::<Map>(&b).ok())
        .filter(|m| m.schema == 3 && m.root == name);
    if !write && old.is_none() {
        return Err("map unavailable; search source".into());
    }
    let mut map = if cmd == "rebuild" {
        Map::default()
    } else {
        old.unwrap_or_default()
    };
    let stamp = if matches!(cmd.as_str(), "index" | "rebuild" | "forget") {
        None
    } else {
        freshness::snapshot(&root, &map.directories).ok()
    };
    let current = map.day == day && stamp.as_ref() == Some(&map.stamp);
    let policy_changed = stamp.as_ref().is_none_or(|s| s.rules != map.stamp.rules);
    let mut v = match cmd.as_str() {
        "query" | "text" | "impact" if policy_changed => {
            json!({"results":[],"stale":true,"truncated":false,"indexed":map.day,"reason":"ignore rules or directory access changed; refresh index"})
        }
        "advise" | "remember" | "recall" if policy_changed => {
            return Err("refresh index after ignore or directory changes".into());
        }
        "advise" | "remember" | "forget" | "recall" => {
            assist::run(&root, &dir, &map, &cmd, args.next())?
        }
        "daily" if current => json!({"mode":"current"}),
        "index" | "daily" | "rebuild" => refresh(&root, &mut map, day, &dir)?,
        "status" => json!({"day":map.day,"files":map.files.len(),"current":current}),
        "impact" => impact(
            &root,
            &map,
            &args
                .next()
                .filter(|q| !q.trim().is_empty() && q.len() < 256)
                .ok_or("provide a search term")?,
        ),
        "query" | "text" => search(
            &root,
            &map,
            &args
                .next()
                .filter(|x| !x.trim().is_empty() && x.len() < 256)
                .ok_or("provide a search term")?,
            &cmd,
        ),
        _ => return Err("unknown command".into()),
    };
    if !current && matches!(cmd.as_str(), "query" | "text" | "impact" | "advise") {
        v["stale"] = json!(true);
        if cmd == "advise" {
            v["broaden"] = json!(true);
        }
    }
    v["schema"] = json!(1);
    Ok(v)
}
fn main() {
    match run() {
        Ok(v) => println!("{v}"),
        Err(e) => {
            eprintln!("{}", json!({"schema":1,"error":e.to_string()}));
            std::process::exit(1)
        }
    }
}
