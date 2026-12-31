use super::*;
use std::collections::BTreeSet;
use std::io::Read;

#[derive(Default, Deserialize, Serialize)]
#[serde(default, deny_unknown_fields)]
struct Evidence {
    id: String,
    kind: String,
    note: String,
    retry: String,
    files: Vec<String>,
    hashes: BTreeMap<String, String>,
    revision: String,
    recorded: i64,
    ttl_days: u32,
    task: String,
    model: String,
    success: Option<bool>,
    tokens: u64,
    seconds: u64,
}

fn valid(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= 80
        && s.bytes()
            .all(|c| c.is_ascii_alphanumeric() || b"-_.".contains(&c))
}

fn git(root: &Path, args: &[&str]) -> Option<String> {
    let out = std::process::Command::new("git")
        .current_dir(root)
        .args(args)
        .output()
        .ok()?;
    out.status.success().then(|| {
        String::from_utf8_lossy(&out.stdout)
            .trim_end_matches(['\r', '\n'])
            .to_string()
    })
}

impl Evidence {
    fn stamp(&mut self, root: &Path, map: &Map) -> Result<()> {
        if !valid(&self.id)
            || !matches!(
                self.kind.as_str(),
                "fact" | "decision" | "failure" | "assumption" | "preference" | "task" | "outcome"
            )
            || self.files.is_empty()
            || self.files.len() > 20
            || self.note.trim().is_empty()
            || self.note.len() + self.retry.len() > 800
            || self.ttl_days > 3650
            || (self.kind == "failure" && self.retry.trim().is_empty())
            || (self.kind == "outcome"
                && (!valid(&self.task) || !valid(&self.model) || self.success.is_none()))
        {
            return Err("invalid evidence, dependencies or retry condition".into());
        }
        let private = regex::Regex::new(
            r"(?i)(password|bearer |token\s*[:=]|api[_-]?key|private key|://|sk-[a-z0-9]{12}|\.env\b)",
        )?;
        if private.is_match(&format!(
            "{} {} {} {}",
            self.note, self.retry, self.task, self.model
        )) {
            return Err("omit sensitive material".into());
        }
        self.hashes.clear();
        for path in &self.files {
            let hash = digest(&read(root, path).ok_or("unreadable dependency")?);
            if map.files.get(path).is_none_or(|e| e.hash != hash) {
                return Err("refresh index before saving evidence".into());
            }
            self.hashes.insert(path.clone(), hash);
        }
        self.recorded = chrono::Utc::now().timestamp();
        self.revision = git(root, &["rev-parse", "--verify", "HEAD"]).unwrap_or_default();
        Ok(())
    }
    fn current(&self, root: &Path, map: &Map) -> bool {
        (self.ttl_days == 0
            || chrono::Utc::now().timestamp()
                < self
                    .recorded
                    .saturating_add(i64::from(self.ttl_days) * 86400))
            && !self.hashes.is_empty()
            && self.hashes.iter().all(|(p, h)| {
                map.files.get(p).is_some_and(|e| e.hash == *h)
                    && read(root, p).is_some_and(|s| digest(&s) == *h)
            })
    }
}

#[derive(Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
struct Request {
    files: Vec<String>,
    budget: Option<usize>,
    task: String,
    delegation: bool,
    models: Vec<Model>,
    diff: bool,
    overhead: u64,
    max_cost: Option<u64>,
    reads: Vec<String>,
}
#[derive(Deserialize, Serialize)]
struct Model {
    name: String,
    effort: String,
    cost: u64,
    #[serde(default)]
    tier: String,
}

#[derive(Default, Serialize)]
struct Stats {
    runs: u64,
    wins: u64,
    tokens: u64,
    seconds: u64,
}
fn choose(r: &Request, history: &BTreeMap<&str, Stats>, complex: bool) -> Value {
    if !r.delegation
        || !matches!(
            r.task.as_str(),
            "lookup" | "review" | "implementation" | "architecture" | "diagnosis"
        )
    {
        return json!("main");
    }
    let mut candidates = Vec::new();
    for m in &r.models {
        let tier = if m.tier.is_empty() { &m.name } else { &m.tier };
        let effort = match m.effort.as_str() {
            "low" => 1,
            "medium" => 2,
            "high" => 3,
            _ => continue,
        };
        let min = if complex || r.task == "architecture" {
            2
        } else {
            1
        };
        if !valid(&m.name)
            || effort < min
            || match tier.as_str() {
                "terra" => r.task != "lookup" || effort != 1,
                "sol" => false,
                "astra" => effort > 2 || !matches!(r.task.as_str(), "architecture" | "diagnosis"),
                _ => true,
            }
        {
            continue;
        }
        let (runs, wins) = history
            .get(m.name.as_str())
            .map(|s| (s.runs, s.wins))
            .unwrap_or_default();
        let Some(total) = m.cost.checked_add(r.overhead) else {
            continue;
        };
        if r.max_cost.is_some_and(|limit| total > limit) || (runs >= 3 && wins * 2 < runs) {
            continue;
        }
        let score = u128::from(total) * (runs + 2) as u128 * 100 / (wins + 1) as u128;
        candidates.push((score, effort, m, runs, wins));
    }
    candidates.sort_by_key(|x| (x.0, x.1));
    match candidates.first() {
        Some((_, _, m, runs, wins)) => {
            json!({"name":m.name,"effort":m.effort,"cost":m.cost,"prior_runs":runs,"wins":wins,"advisory":true})
        }
        None => json!("main"),
    }
}

fn language(path: &str) -> &str {
    match path.rsplit('.').next().unwrap_or("") {
        "ts" | "tsx" | "js" | "jsx" | "mjs" | "cjs" => "js",
        "ps1" | "psm1" => "ps",
        "c" | "cc" | "cpp" | "h" | "hpp" => "c",
        "md" | "toml" | "html" | "json" | "yaml" | "yml" | "txt" | "tex" => "doc",
        ext => ext,
    }
}
fn is_test(path: &str) -> bool {
    let path = path.to_lowercase();
    let name = path.rsplit('/').next().unwrap_or("");
    language(&path) != "doc"
        && !path.contains("/fixtures/")
        && (path
            .split('/')
            .any(|p| matches!(p, "tests" | "test" | "__tests__"))
            || name.starts_with("test_")
            || name.ends_with("_test.go")
            || name.contains(".test.")
            || name.contains(".spec.")
            || name.ends_with("tests.rs")
            || name.contains("_test.")
            || name.ends_with("test.java"))
}

fn advise(root: &Path, map: &Map, mut r: Request, records: &[&Evidence]) -> Result<Value> {
    if r.diff {
        for args in [
            vec!["diff", "--name-only", "-z", "--no-ext-diff", "HEAD", "--"],
            vec!["ls-files", "-z", "--others", "--exclude-standard"],
        ] {
            let paths = git(root, &args).ok_or("cannot inspect Git changes; supply files")?;
            r.files
                .extend(paths.split_terminator('\0').map(|s| s.replace('\\', "/")));
        }
    }
    let mut seen = BTreeSet::new();
    let mut duplicates = 0;
    for p in &r.reads {
        if !seen.insert(p.clone()) {
            duplicates += 1
        }
    }
    let mut changed = BTreeSet::new();
    let mut keys = BTreeSet::new();
    let mut broaden = r.files.is_empty()
        || r.files.len() > 128
        || map.day != chrono::Local::now().format("%F").to_string();
    let stem = |p: &str| {
        Path::new(p)
            .file_stem()
            .unwrap_or_default()
            .to_string_lossy()
            .to_lowercase()
    };
    for p in r.files.iter().take(128) {
        let Some(e) = map.files.get(p) else {
            broaden = true;
            continue;
        };
        if !changed.insert(p.clone()) {
            duplicates += 1;
            continue;
        }
        keys.insert(stem(p));
        keys.extend(
            e.symbols
                .iter()
                .map(|(_, n)| format!("{}:{}", language(p), n.to_lowercase())),
        );
        if p.ends_with(".toml")
            || p.ends_with(".json")
            || p.ends_with(".yml")
            || p.ends_with(".yaml")
        {
            broaden = true
        }
    }
    let mut edges = BTreeMap::<String, BTreeSet<&str>>::new();
    let mut verified_sizes = BTreeMap::new();
    for (p, e) in &map.files {
        let Some(t) = read(root, p).filter(|s| digest(s) == e.hash) else {
            broaden = true;
            continue;
        };
        verified_sizes.insert(p, t.len());
        if language(p) == "doc" {
            continue;
        }
        for n in e.calls.clone().unwrap_or_else(|| scan::call_names(p, &t)) {
            edges
                .entry(format!("{}:{}", language(p), n.to_lowercase()))
                .or_default()
                .insert(p);
        }
        for (_, n) in &e.links {
            edges.entry(stem(n)).or_default().insert(p);
        }
    }
    let mut affected = changed.clone();
    for depth in 0..5 {
        let mut next = BTreeSet::new();
        for k in &keys {
            for p in edges.get(k).into_iter().flatten() {
                if affected.len() >= 256 {
                    broaden = true;
                    break;
                }
                if affected.insert(p.to_string()) && !is_test(p) {
                    next.insert(stem(p));
                    next.extend(
                        map.files[*p]
                            .symbols
                            .iter()
                            .map(|(_, n)| format!("{}:{}", language(p), n.to_lowercase())),
                    );
                }
            }
        }
        if next.is_empty() {
            break;
        }
        if depth == 4 {
            broaden = true
        }
        keys = next;
    }
    let tests: Vec<_> = affected.iter().filter(|p| is_test(p)).collect();
    broaden |= tests.is_empty() || affected.len() > 32 || changed.len() > 8;
    let budget = r.budget.unwrap_or(8000);
    let mut used = 0;
    let mut selected = Vec::new();
    let mut deferred = Vec::new();
    for p in changed.iter().chain(affected.difference(&changed)) {
        if !seen.insert(p.clone()) {
            duplicates += 1;
            continue;
        }
        let Some(size) = verified_sizes.get(p) else {
            broaden = true;
            deferred.push(p);
            continue;
        };
        let estimate = size.div_ceil(3);
        if used + estimate > budget {
            deferred.push(p);
            continue;
        }
        used += estimate;
        selected.push(p);
    }
    let mut evidence = Vec::new();
    for item in records
        .iter()
        .rev()
        .filter(|e| e.files.iter().any(|p| affected.contains(p)))
    {
        let n = (item.note.len() + item.retry.len()).div_ceil(3);
        if used + n <= budget && evidence.len() < 8 {
            evidence.push(&item.id);
            used += n
        }
    }
    let mut history = BTreeMap::<&str, Stats>::new();
    for e in records
        .iter()
        .filter(|e| e.kind == "outcome" && e.task == r.task)
    {
        let row = history.entry(&e.model).or_default();
        row.runs += 1;
        row.wins += u64::from(e.success == Some(true));
        row.tokens = row.tokens.saturating_add(e.tokens);
        row.seconds = row.seconds.saturating_add(e.seconds);
    }
    let route = choose(&r, &history, changed.len() > 2 || affected.len() > 8);
    Ok(
        json!({"route":route,"history":history,"tests":tests,"affected":affected,"broaden":broaden,"duplicates":duplicates,
        "selected":selected,"deferred":deferred,"estimate":used,"budget":budget,"evidence_ids":evidence,
        "confidence":"lexical only; verify in source and broaden tests if uncertain"}),
    )
}

pub(super) fn run(
    root: &Path,
    dir: &Path,
    map: &Map,
    cmd: &str,
    arg: Option<String>,
) -> Result<Value> {
    let mut input = arg.unwrap_or_default();
    if input == "-" {
        input.clear();
        std::io::stdin().take(65542).read_to_string(&mut input)?;
        if input.starts_with('\u{feff}') {
            input.remove(0);
        }
        if input.len() > 65538 {
            return Err("request too large".into());
        }
        input.truncate(input.trim_end_matches(['\r', '\n']).len());
    }
    if input.len() > 65536 {
        return Err("request too large".into());
    }
    let branch = git(root, &["symbolic-ref", "-q", "HEAD"])
        .or_else(|| git(root, &["rev-parse", "--verify", "HEAD"]))
        .unwrap_or_default();
    let path = dir.join(format!("evidence-{}.json", digest(&branch)));
    if fs::symlink_metadata(&path).is_ok_and(|m| link(&m)) {
        return Err("linked evidence file".into());
    }
    let mut items: Vec<Evidence> = match fs::read(&path) {
        Ok(bytes) => serde_json::from_slice(&bytes)?,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Vec::new(),
        Err(e) => return Err(e.into()),
    };
    if matches!(cmd, "remember" | "forget") {
        if cmd == "remember" {
            let mut item: Evidence = serde_json::from_str(&input)?;
            item.stamp(root, map)?;
            items.retain(|e| e.id != item.id);
            if items.len() >= 256 {
                return Err("forget obsolete evidence first".into());
            }
            items.push(item);
        } else {
            if !valid(&input) {
                return Err("provide evidence id".into());
            }
            items.retain(|e| e.id != input);
        }
        let tmp = path.with_extension(format!("{}.tmp", std::process::id()));
        let mut f = fs::File::create_new(&tmp)?;
        let result = (|| -> Result<()> {
            f.write_all(&serde_json::to_vec(&items)?)?;
            f.sync_all()?;
            drop(f);
            fs::rename(&tmp, path)?;
            Ok(())
        })();
        if result.is_err() {
            let _ = fs::remove_file(tmp);
        }
        result?;
        return Ok(json!({"records":items.len()}));
    }
    let (active, stale): (Vec<_>, Vec<_>) = items.iter().partition(|e| e.current(root, map));
    if cmd == "advise" {
        return advise(root, map, serde_json::from_str(&input)?, &active);
    }
    let query = input.to_lowercase();
    let matches: Vec<_> = active
        .into_iter()
        .rev()
        .filter(|e| {
            format!("{} {} {} {}", e.id, e.note, e.kind, e.files.join(" "))
                .to_lowercase()
                .contains(&query)
        })
        .take(12)
        .collect();
    Ok(
        json!({"active":matches,"stale":stale.iter().map(|e|&e.id).collect::<Vec<_>>(),"scope":"checkout and branch"}),
    )
}
