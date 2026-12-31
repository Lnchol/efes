use regex::Regex;
use serde::{Deserialize, Serialize};
use std::sync::LazyLock;
#[derive(Serialize, Deserialize, Default)]
pub struct Entry {
    pub hash: String,
    pub symbols: Vec<(usize, String)>,
    pub links: Vec<(usize, String)>,
    #[serde(default)]
    pub calls: Option<Vec<String>>,
}
static DECL: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?i)^\s*(?:(?:pub(?:\(crate\))?|open|private|internal|public|protected|sealed|abstract|async|export|default|static|unsafe|suspend|final|inline|override|mutating|partial|virtual|consteval)\s+)*(?:fn|function|func|fun|class|type|trait|enum|struct|interface|record|namespace|object|protocol|mod|const|let|var|def)\s+(?:mut\s+|\([^)]*\)\s*)?([\w$-]+)").unwrap()
});
static MATLAB: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"^\s*function\s+(?:\[[^\]]+\]|\w+)\s*=\s*(\w+)").unwrap());
fn declaration(ext: &str, line: &str) -> Option<String> {
    if ext == "m"
        && let Some(name) = capture(&MATLAB, line)
    {
        return Some(name);
    }
    capture(&DECL, line)
}
static TYPED: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"^\s*(?:[\w:<>,\[\]*&?]+\s+)+([\w:]+)\s*\(").unwrap());
static KEY: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r#"(?m)^\s*(?:#{1,6}\s+([^\r\n]+)|"([\w.-]+)"\s*:|([\w.-]+)\s*:(?:\s|$)|\[([\w.-]+)\]|([\w.-]+)\s*=|\\(?:section|label|chapter|subsection)\{([^}]+)\}|[.#]([\w-]+)\s*\{|.*?\bid=["']([\w-]+))"#).unwrap()
});
static LINK: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r#"(?i)(?:\]\(|(?:href|src)\s*=\s*["']|\\(?:input|include|ref|usepackage)\{|(?:\b(?:from|import|use|mod|using|require|source)|#include|@import|url)\s*[\("'< ]+|^\s*\.\s+['"]?|['"])([\w./:@$-]+(?:\\[\w.-]+)*)"#).unwrap()
});
static CALL: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\b([\w-]+)\s*\(").unwrap());
fn capture(r: &Regex, s: &str) -> Option<String> {
    let caps = r.captures(s)?;
    caps.iter()
        .skip(1)
        .flatten()
        .next()
        .map(|m| m.as_str().trim().chars().take(160).collect())
}
pub fn call_names(path: &str, text: &str) -> Vec<String> {
    let mut names: Vec<_> = callers(path, text).into_iter().map(|(_, n, _)| n).collect();
    names.sort_unstable();
    names.dedup();
    names
}
pub fn parse(path: &str, hash: String, text: &str) -> Entry {
    let mut item = Entry {
        hash,
        calls: Some(call_names(path, text)),
        ..Default::default()
    };
    let ext = path.rsplit('.').next().unwrap_or("").to_ascii_lowercase();
    let doc = matches!(
        ext.as_str(),
        "md" | "markdown" | "tex" | "html" | "htm" | "css" | "json" | "toml" | "yaml" | "yml"
    );
    let typed = matches!(
        ext.as_str(),
        "c" | "h" | "cpp" | "cxx" | "hpp" | "cc" | "cs" | "java"
    );
    for (i, line) in text.lines().enumerate() {
        let l = line.trim_start();
        if l.len() > 8192
            || l.starts_with("//")
            || (!doc && l.starts_with('#') && !l.starts_with("#include"))
        {
            continue;
        }
        let name = if doc {
            capture(&KEY, l)
        } else {
            declaration(&ext, l).or_else(|| {
                if typed && !l.starts_with("return ") {
                    capture(&TYPED, l)
                } else {
                    None
                }
            })
        };
        if let Some(n) = name {
            item.symbols.push((i + 1, n));
        }
        if ext == "rs"
            && let Some(import) = l.strip_prefix("pub ").unwrap_or(l).strip_prefix("use ")
        {
            for segment in import.split("::").take(16).skip(1) {
                let part = segment.split([';', '{', ' ', ',']).next().unwrap_or("");
                if !part.is_empty()
                    && part.len() <= 128
                    && part.chars().all(|c| c == '_' || c.is_alphanumeric())
                {
                    item.links.push((i + 1, part.to_string()));
                }
            }
        }
        for c in LINK.captures_iter(l).take(16) {
            let v = &c[1];
            if v.len() <= 200
                && !v.contains("://")
                && (v.contains(['.', '/', ':', '\\']) || !c[0].starts_with(['\'', '"']))
            {
                item.links.push((i + 1, v.replace('\\', "/")));
            }
        }
    }
    item
}
static STRINGS_ONLY: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r#""(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'"#).unwrap());
static STRINGS_AND_SLASH_COMMENTS: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r#""(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|//.*"#).unwrap());
static FUNCTION: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"(?i)\b(?:function|fn|func|fun)\s+").unwrap());

pub fn callers(path: &str, text: &str) -> Vec<(usize, String, Option<String>)> {
    let ext = path.rsplit('.').next().unwrap_or("").to_ascii_lowercase();
    if ext == "py" {
        let mut result = Vec::new();
        let mut scopes: Vec<(usize, String)> = vec![];
        for (i, line) in text.lines().enumerate() {
            let clean = STRINGS_ONLY.replace_all(line, " ");
            let l = clean.split('#').next().unwrap();
            let trimmed = l.trim();
            if trimmed.is_empty() {
                continue;
            }
            let indent = l.bytes().take_while(|b| *b == b' ' || *b == b'\t').count();
            while scopes.last().is_some_and(|(ind, _)| indent <= *ind) {
                scopes.pop();
            }
            let owner = scopes.last().map(|(_, n)| n.clone());
            let declaration = if trimmed.starts_with("def ") || trimmed.starts_with("async def ") {
                capture(&DECL, l)
            } else {
                None
            };
            for c in CALL.captures_iter(l) {
                let name = &c[1];
                if declaration.as_deref() != Some(name)
                    && !matches!(name, "if" | "while" | "for" | "with" | "return" | "def")
                {
                    result.push((i + 1, name.to_lowercase(), owner.clone()));
                }
            }
            if let Some(name) = declaration {
                scopes.push((indent, name));
            }
        }
        return result;
    }
    let ps = matches!(ext.as_str(), "ps1" | "psm1");
    let typed = matches!(
        ext.as_str(),
        "c" | "h" | "cpp" | "cxx" | "hpp" | "cc" | "cs" | "java"
    );
    if !ps
        && !typed
        && !matches!(
            ext.as_str(),
            "js" | "ts" | "jsx" | "tsx" | "swift" | "kt" | "rs" | "m" | "go"
        )
    {
        return vec![];
    }
    let mut result = Vec::new();
    let mut scopes: Vec<Option<String>> = vec![];
    let mut pending = None;
    for (i, line) in text.lines().enumerate() {
        let clean = if ps {
            STRINGS_ONLY.replace_all(line, " ")
        } else {
            STRINGS_AND_SLASH_COMMENTS.replace_all(line, " ")
        };
        let l = if ps {
            clean.split('#').next().unwrap()
        } else {
            &clean
        };
        let declaration = if FUNCTION.is_match(l) {
            declaration(&ext, l)
        } else if typed && !l.trim_start().starts_with("return ") {
            capture(&TYPED, l)
        } else {
            None
        };
        if declaration.is_some() {
            pending = declaration.clone()
        }
        for chunk in l.split_inclusive(['{', '}', ';']) {
            let owner = scopes.iter().rev().flatten().next();
            let mut add = |name: &str| {
                if declaration.as_deref() != Some(name)
                    && !matches!(name, "if" | "while" | "for" | "switch" | "catch")
                {
                    result.push((i + 1, name.to_lowercase(), owner.cloned()));
                }
            };
            for c in CALL.captures_iter(chunk) {
                add(&c[1])
            }
            if ps {
                for word in chunk
                    .split_whitespace()
                    .map(|w| {
                        w.trim_start_matches(['(', '{', '&', '!', '@'])
                            .trim_end_matches([')', ';', '}', '{', ',', '|'])
                    })
                    .filter(|w| w.contains('-') && w.starts_with(char::is_alphabetic))
                {
                    add(word)
                }
            }
            if chunk.ends_with('{') {
                scopes.push(pending.take())
            }
            if chunk.ends_with('}') {
                scopes.pop();
                pending = None
            }
            if chunk.ends_with(';') {
                pending = None
            }
        }
    }
    result
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn formats() {
        for (ext, s) in [
            ("rs", "pub fn alpha()"),
            ("ps1", "function alpha {"),
            ("md", "# alpha"),
            ("json", r#""alpha": 1"#),
            ("toml", "[alpha]"),
            ("swift", "private func alpha()"),
            ("js", "export function alpha()"),
            ("ts", "interface alpha {"),
            ("html", r#"<div id="alpha">"#),
            ("css", ".alpha {"),
            ("c", "int alpha(void)"),
            ("cpp", "void alpha()"),
            ("cs", "public int alpha()"),
            ("java", "public void alpha()"),
            ("kt", "fun alpha()"),
            ("go", "func alpha() {"),
            ("py", "def alpha():"),
            ("yaml", "alpha: value"),
            ("yml", "alpha:"),
            ("m", "function y = alpha(x)"),
            ("tex", r"\section{alpha}"),
        ] {
            assert_eq!(
                parse(ext, String::new(), s).symbols,
                vec![(1, "alpha".into())],
                "{ext}"
            );
        }
    }
    #[test]
    fn python_floor_division_preserves_same_line_caller() {
        let found = callers("app.py", "def outer():\n    a = b // c; helper()\n");
        assert!(
            found.iter().any(|(line, name, owner)| *line == 2
                && name == "helper"
                && owner.as_deref() == Some("outer")),
            "{found:?}"
        );
    }
    #[test]
    fn powershell_slash_and_punctuated_cmdlet_callers() {
        let src = concat!(
            "function Outer {\n",
            "    $x = foo//bar; Invoke-AfterSlash\n",
            "    (Invoke-Parens)\n",
            "    Invoke-Pipe| ForEach-Object { $_ }\n",
            "    &(Invoke-Amp)\n",
            "    # Invoke-Commented\n",
            "}\n",
        );
        let found = callers("script.ps1", src);
        for expected in [
            (2, "invoke-afterslash"),
            (3, "invoke-parens"),
            (4, "invoke-pipe"),
            (5, "invoke-amp"),
        ] {
            assert!(
                found.iter().any(|(line, name, owner)| *line == expected.0
                    && name == expected.1
                    && owner.as_deref() == Some("Outer")),
                "missing {expected:?} in {found:?}"
            );
        }
        assert!(
            !found.iter().any(|(_, name, _)| name == "invoke-commented"),
            "{found:?}"
        );
    }
}
