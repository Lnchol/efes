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
fn windows_stdin_accepts_utf8_preamble() {
    use std::{io::Write, process::Stdio};
    let f = Fixture::new("preamble");
    f.put("entry.rs", "fn start() {}");
    f.run(&["index"]);
    let mut child = Command::new(env!("CARGO_BIN_EXE_efesmap"))
        .current_dir(f.0.join("src"))
        .env("EFESMAP_HOME", f.0.join("cache"))
        .args(["advise", "-"])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    child
        .stdin
        .take()
        .unwrap()
        .write_all(b"\xef\xbb\xbf{\"files\":[\"entry.rs\"]}\r\n")
        .unwrap();
    let out = child.wait_with_output().unwrap();
    assert!(out.status.success());
    assert_eq!(
        serde_json::from_slice::<Value>(&out.stdout).unwrap()["selected"][0],
        "entry.rs"
    );
}
#[test]
fn cache_is_never_an_input() {
    let f = Fixture::new("cache-boundary");
    f.put("api.rs", "fn run() {}");
    let home = f.0.join("src/cache");
    let run = |cmd: &str| {
        let out = Command::new(env!("CARGO_BIN_EXE_efesmap"))
            .current_dir(f.0.join("src"))
            .env("EFESMAP_HOME", &home)
            .arg(cmd)
            .output()
            .unwrap();
        assert!(out.status.success(), "{out:?}");
        serde_json::from_slice::<Value>(&out.stdout).unwrap()
    };
    assert_eq!(run("index")["files"], 1);
    assert_eq!(run("index")["files"], 1);
    assert_eq!(run("daily")["mode"], "current");
}
#[test]
fn stale_inputs_and_unread_files_do_not_count_as_verified_context() {
    let f = Fixture::new("changed");
    f.put("feature.rs", "fn before() {}");
    f.run(&["index"]);
    f.put("feature.rs", "fn after_change() {}");
    let advice = f.run(&["advise", r#"{"files":["feature.rs"]}"#]);
    assert_eq!(advice["broaden"], true);
    assert_eq!(advice["stale"], true);
    assert_eq!(advice["selected"], serde_json::json!([]));
}
#[test]
fn same_day_refresh_tracks_changes_and_ignore_rules() {
    let f = Fixture::new("freshness");
    f.put("keep.rs", "fn original() {}");
    f.run(&["index"]);
    f.put("keep.rs", "fn edited() {}");
    assert_eq!(f.run(&["status"])["current"], false);
    assert_eq!(f.run(&["query", "edited"])["stale"], true);
    assert_eq!(f.run(&["daily"])["parsed"], 1);
    assert_eq!(f.run(&["query", "edited"])["results"][0]["owner"], "edited");
    f.put("more.rs", "fn other() {}");
    assert_eq!(f.run(&["daily"])["files"], 2);
    f.run(&[
        "remember",
        r#"{"id":"local","kind":"decision","note":"Use other","files":["more.rs"]}"#,
    ]);
    f.put(".efesmapignore", "more.rs\n");
    assert_eq!(f.run(&["query", "other"])["results"], serde_json::json!([]));
    assert_eq!(f.run(&["daily"])["removed"], 1);
    assert_eq!(f.run(&["recall"])["stale"][0], "local");
    fs::remove_file(f.0.join("src/keep.rs")).unwrap();
    assert_eq!(f.run(&["daily"])["files"], 0);
}
#[test]
fn exact_boundaries_and_path_ranking() {
    let f = Fixture::new("limits");
    f.put("a.rs", &"fn target() {}\n".repeat(40));
    for i in 0..50 {
        f.put(&format!("a{i}target.rs"), "");
    }
    f.put("target.rs", "fn sample() {}");
    f.run(&["index"]);
    assert_eq!(
        f.run(&["query", "target.rs"])["results"][0]["path"],
        "target.rs"
    );
    assert_eq!(
        f.run(&["text", "target"])["results"]
            .as_array()
            .unwrap()
            .len(),
        40
    );
    assert_eq!(f.run(&["text", "target"])["truncated"], false);
    f.put("a.rs", &"fn unique() {}\n".repeat(40));
    f.run(&["index"]);
    assert_eq!(f.run(&["query", "unique"])["truncated"], false);
    f.put("a.rs", &"fn unique() {}\n".repeat(41));
    f.run(&["index"]);
    assert_eq!(f.run(&["text", "unique"])["truncated"], true);
}
#[test]
fn rust_bindings_and_file_impacts() {
    let f = Fixture::new("rust-edges");
    f.put(
        "engine.rs",
        "pub fn compute() {}\nfn execute() {\n let result = compute();\n}\n",
    );
    f.put(
        "client.rs",
        "use crate::engine::compute;\nfn caller() { compute(); }",
    );
    f.run(&["index"]);
    assert_eq!(f.run(&["query", "result"])["results"][0]["line"], 3);
    assert_eq!(
        f.run(&["query", "compute"])["results"]
            .as_array()
            .unwrap()
            .iter()
            .filter(|v| v["kind"] == "symbol")
            .count(),
        1
    );
    assert!(
        f.run(&["impact", "engine.rs"])["results"]
            .as_array()
            .unwrap()
            .iter()
            .any(|v| v["path"] == "client.rs")
    );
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

#[test]
fn evidence_and_advice() {
    let f = Fixture::new("evidence");
    f.put("calc.rs", "pub fn total() {}");
    f.put("test_calc.rs", "fn check() { total(); }");
    f.put("test_notes.md", "# total\n total()");
    f.put("test_other.py", "def unrelated(): total()");
    f.run(&["index"]);
    let save = r#"{"id":"sum","kind":"failure","note":"Use integer arithmetic","files":["calc.rs"],"retry":"When input types change"}"#;
    f.run(&["remember", save]);
    assert_eq!(
        f.run(&["recall", "integer"])["active"]
            .as_array()
            .unwrap()
            .len(),
        1
    );
    let req = r#"{"files":["calc.rs","calc.rs"],"budget":100,"task":"review","delegation":true,"models":[{"name":"sol","effort":"low","cost":1},{"name":"astra","effort":"high","cost":0}]}"#;
    let a = f.run(&["advise", req]);
    assert_eq!(a["tests"][0], "test_calc.rs");
    assert_eq!(a["tests"].as_array().unwrap().len(), 1);
    assert_eq!(
        a["selected"],
        serde_json::json!(["calc.rs", "test_calc.rs"])
    );
    assert_eq!(a["duplicates"], 1);
    assert_eq!(a["route"]["name"], "sol");
    f.put("calc.rs", "fn replaced() {}");
    assert_eq!(f.run(&["recall"])["stale"][0], "sum");
    let b = f.run(&["advise", r#"{"files":["calc.rs"],"budget":1}"#]);
    assert_eq!(b["broaden"], true);
    assert_eq!(b["route"], "main");
    assert!(b["selected"].as_array().unwrap().is_empty());
    f.run(&["forget", "sum"]);
    assert!(f.run(&["recall"])["stale"].as_array().unwrap().is_empty());
}

#[test]
fn advice_uses_history_and_bounded_cost() {
    let f = Fixture::new("history");
    f.put("api.rs", "fn serve() {}");
    f.run(&["index"]);
    let req = r#"{"task":"implementation","files":["api.rs"],"delegation":true,"models":[{"tier":"sol","name":"one","effort":"low","cost":1},{"tier":"sol","name":"two","effort":"low","cost":2}],"max_cost":3,"overhead":1}"#;
    assert_eq!(f.run(&["advise", req])["route"]["name"], "one");
    for id in ["a", "b", "c"] {
        let row = serde_json::json!({"kind":"outcome","id":id,"note":"Regression","files":["api.rs"],"task":"implementation","model":"one","success":false,"tokens":100,"seconds":10});
        f.run(&["remember", &row.to_string()]);
    }
    let report = f.run(&["advise", req]);
    assert_eq!(report["route"]["name"], "two");
    assert_eq!(report["history"]["one"]["tokens"], 300);
    assert_eq!(report["broaden"], true);
    let expensive = req.replace("max_cost\":3", "max_cost\":1");
    assert_eq!(f.run(&["advise", &expensive])["route"], "main");
    let bad = Command::new(env!("CARGO_BIN_EXE_efesmap"))
        .current_dir(f.0.join("src"))
        .env("EFESMAP_HOME", f.0.join("cache"))
        .args([
            "remember",
            r#"{"id":"bad","kind":"fact","note":"password: example","files":["api.rs"]}"#,
        ])
        .output()
        .unwrap();
    assert!(!bad.status.success());
}
