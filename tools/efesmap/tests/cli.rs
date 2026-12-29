use serde_json::Value;
use std::{fs, path::PathBuf, process::Command};
struct Fixture(PathBuf);
impl Fixture {
    fn new(id: &str) -> Self {
        let root = std::env::temp_dir().join(format!("efesmap test é {} {id}", std::process::id()));
        fs::create_dir(&root).unwrap();
        fs::create_dir(root.join("src")).unwrap();
        Self(root)
    }
    fn run(&self, args: &[&str]) -> Value {
        let o = Command::new(env!("CARGO_BIN_EXE_efesmap"))
            .current_dir(self.0.join("src"))
            .env("EFESMAP_HOME", self.0.join("cache"))
            .args(args)
            .output()
            .unwrap();
        assert!(o.status.success(), "{:?}", o);
        serde_json::from_slice(&o.stdout).unwrap()
    }
    fn put(&self, p: &str, t: &str) {
        fs::write(self.0.join("src").join(p), t).unwrap()
    }
}
impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}
#[test]
fn lifecycle() {
    let f = Fixture::new("index");
    for path in [".env", "ignored.rs", "secret.key", "credentials.json"] {
        f.put(path, "fn Hidden() {}");
    }
    f.put(".gitignore", "ignored.rs");
    f.put("a.rs", "fn start() { finish(); }\nfn finish() {}");
    f.put("notes.md", "# New feature\n[code](a.rs)");
    assert_eq!(f.run(&["index"])["parsed"], 2);
    assert_eq!(f.run(&["index"])["parsed"], 0);
    assert_eq!(f.run(&["daily"])["mode"], "current");
    assert_eq!(f.run(&["query", "finish"])["results"][0]["line"], 2);
    assert_eq!(f.run(&["impact", "finish"])["results"][0]["owner"], "start");
    assert_eq!(f.run(&["text", "hidden"])["results"], serde_json::json!([]));
    f.put("a.rs", "fn changed() {}");
    assert_eq!(
        f.run(&["query", "finish"])["results"],
        serde_json::json!([])
    );
    assert_eq!(f.run(&["index"])["parsed"], 1);
    fs::rename(f.0.join("src/a.rs"), f.0.join("src/b.rs")).unwrap();
    fs::remove_file(f.0.join("src/notes.md")).unwrap();
    assert_eq!(f.run(&["index"])["removed"], 2);
    assert_eq!(f.run(&["query", "changed"])["results"][0]["path"], "b.rs");
    assert_eq!(f.run(&["status"])["files"], 1);
}
#[test]
#[ignore = "10k file local benchmark"]
fn benchmark() {
    let f = Fixture::new("bench");
    for i in 0..10000 {
        f.put(&format!("{i}.rs"), &format!("pub fn sample{i}() {{}}"));
    }
    let start = std::time::Instant::now();
    assert_eq!(f.run(&["index"])["parsed"], 10000);
    println!("cold {:?}", start.elapsed());
    for cmd in ["query", "daily"] {
        let mut runs = Vec::new();
        for _ in 0..30 {
            let start = std::time::Instant::now();
            let v = f.run(&[cmd, "sample9999"]);
            runs.push(start.elapsed());
            if cmd == "query" {
                assert_eq!(v["results"][0]["path"], "9999.rs");
            }
        }
        runs.sort();
        println!("{} p95 {:?}", cmd, runs[28]);
    }
    f.put("9.rs", "fn changed(){}");
    let start = std::time::Instant::now();
    assert_eq!(f.run(&["index"])["parsed"], 1);
    println!("incremental {:?}", start.elapsed());
}
#[test]
fn callers_and_dependencies() {
    let f = Fixture::new("scope");
    f.put("entry.ps1","function Outer {\n if ($true) { Write-Output '}' }\n Invoke-Target\n}\nInvoke-Target\n# Invoke-Target");
    f.put(
        "main.ts",
        "import {x} from './Core';\nfunction a() { const n = 1;\n x(); }\n x();",
    );
    f.put("consumer.ts", "import './main';");
    f.put("app.py", "def outer():\n    helper()\nhelper()\n");
    f.put("svc.go", "func outer() { helper() }\n");
    f.put("config.yaml", "service_name: api\n");
    f.run(&["index"]);
    let ps = f.run(&["impact", "Invoke-Target"]);
    assert_eq!(ps["results"][0]["owner"], "Outer");
    assert!(ps["results"][1]["owner"].is_null(), "{ps}");
    let hits = f.run(&["impact", "x"]);
    assert_eq!(hits["results"][0]["owner"], "a");
    assert!(hits["results"][1]["owner"].is_null());
    let links = f.run(&["impact", "Core.ts"]);
    assert_eq!(links["results"][1]["path"], "consumer.ts", "{links}");
    let py = f.run(&["impact", "helper"]);
    assert!(
        py["results"]
            .as_array()
            .unwrap()
            .iter()
            .any(|r| r["path"] == "app.py" && r["owner"] == "outer"),
        "{py}"
    );
    assert!(
        py["results"]
            .as_array()
            .unwrap()
            .iter()
            .any(|r| r["path"] == "app.py" && r["owner"].is_null()),
        "{py}"
    );
    assert!(
        py["results"]
            .as_array()
            .unwrap()
            .iter()
            .any(|r| r["path"] == "svc.go" && r["owner"] == "outer"),
        "{py}"
    );
    let yml = f.run(&["query", "service_name"]);
    assert_eq!(yml["results"][0]["path"], "config.yaml", "{yml}");
}
#[test]
fn ignores_recovery_and_lock() {
    let f = Fixture::new("guards");
    f.put("keep.rs", "fn keep() {}");
    f.put(".efesmapignore", "new.rs");
    f.put("new.rs", "fn hidden() {}");
    assert_eq!(f.run(&["daily"])["files"], 1);
    let dir = fs::read_dir(f.0.join("cache"))
        .unwrap()
        .next()
        .unwrap()
        .unwrap()
        .path();
    let lock = fs::File::options()
        .write(true)
        .open(dir.join("lock"))
        .unwrap();
    lock.try_lock().unwrap();
    let result = Command::new(env!("CARGO_BIN_EXE_efesmap"))
        .current_dir(f.0.join("src"))
        .env("EFESMAP_HOME", f.0.join("cache"))
        .arg("index")
        .output()
        .unwrap();
    assert!(!result.status.success());
    assert_eq!(f.run(&["status"])["files"], 1);
    drop(lock);
    fs::write(dir.join("index.json"), "broken").unwrap();
    assert_eq!(f.run(&["daily"])["parsed"], 1);
    f.put(".efesmapignore", "new.rs\nkeep.rs");
    assert_eq!(f.run(&["index"])["removed"], 1);
}
#[test]
fn search_enclosing_owner_for_text_and_reference() {
    let f = Fixture::new("owner");
    f.put(
        "mod.rs",
        "println!(\"needle\");\nfn outer() {\n    println!(\"needle\");\n    include_str!(\"other.rs\");\n}\n",
    );
    f.put("other.rs", "fn target() {}\n");
    f.run(&["index"]);

    let text = f.run(&["text", "needle"]);
    let rows = text["results"].as_array().unwrap();
    assert!(
        rows.iter()
            .any(|r| r["line"] == 1 && r["owner"].is_null() && r["kind"] == "text"),
        "{text}"
    );
    assert!(
        rows.iter()
            .any(|r| r["line"] == 3 && r["owner"] == "outer" && r["kind"] == "text"),
        "{text}"
    );

    let refs = f.run(&["query", "other.rs"]);
    let ref_rows = refs["results"].as_array().unwrap();
    assert!(
        ref_rows
            .iter()
            .any(|r| r["path"] == "other.rs" && r["kind"] == "path" && r["owner"].is_null()),
        "{refs}"
    );
    assert!(
        ref_rows
            .iter()
            .any(|r| r["path"] == "mod.rs" && r["kind"] == "reference" && r["owner"] == "outer"),
        "{refs}"
    );
}
#[test]
fn rank_zero_exact_symbol_survives_many_low_rank_hits() {
    let f = Fixture::new("rank_buckets");
    for i in 0..1050 {
        f.put(&format!("a_{i:04}_needle.rs"), "pub fn wrapper() {}\n");
    }
    f.put("z_exact.rs", "pub fn needle() {}\n");
    assert_eq!(f.run(&["index"])["parsed"], 1051);
    let q = f.run(&["query", "needle"]);
    assert_eq!(q["truncated"], true, "{q}");
    let rows = q["results"].as_array().unwrap();
    assert_eq!(rows.len(), 40, "{q}");
    assert_eq!(rows[0]["path"], "z_exact.rs", "{q}");
    assert_eq!(rows[0]["kind"], "symbol", "{q}");
}
#[test]
fn empty_efesmap_home_falls_back_to_local_appdata() {
    let f = Fixture::new("empty_home");
    f.put("lib.rs", "pub fn ok() {}\n");
    let fallback = f.0.join("fallback_home");
    fs::create_dir(&fallback).unwrap();
    let o = Command::new(env!("CARGO_BIN_EXE_efesmap"))
        .current_dir(f.0.join("src"))
        .env("EFESMAP_HOME", "")
        .env("LOCALAPPDATA", &fallback)
        .env("HOME", &fallback)
        .arg("index")
        .output()
        .unwrap();
    assert!(o.status.success(), "{:?}", o);
    let cache_root = fallback.join(".efesmap");
    assert!(cache_root.is_dir(), "missing fallback dir: {cache_root:?}");
    let entry = fs::read_dir(&cache_root)
        .unwrap()
        .next()
        .unwrap()
        .unwrap()
        .path();
    assert!(entry.join("index.json").is_file(), "{entry:?}");
    assert!(
        !fs::read_dir(&entry).unwrap().any(|e| {
            e.unwrap()
                .file_name()
                .to_string_lossy()
                .starts_with("next.")
        }),
        "leftover temp file in {entry:?}"
    );
}
