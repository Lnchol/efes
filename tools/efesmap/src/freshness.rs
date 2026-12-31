use super::{Result, allowed, link};
use serde::{Deserialize, Serialize};
use std::{fs, path::Path, time::UNIX_EPOCH};

#[derive(Default, Serialize, Deserialize, PartialEq)]
pub(super) struct Stamp {
    pub rules: String,
    tree: String,
}

// Directory enumeration supplies Windows metadata without opening every source file.
// The explicit index command and returned matches still verify content hashes.
pub(super) fn snapshot(root: &Path, dirs: &[String]) -> Result<Stamp> {
    let mut tree = blake3::Hasher::new();
    let mut rules = blake3::Hasher::new();
    for rel in dirs {
        let mut path = root.to_path_buf();
        if !rel.is_empty() {
            for part in rel.split('/') {
                if part.is_empty() || !allowed(part) || part.contains(['\\', ':']) {
                    return Err("invalid cached directory".into());
                }
                path.push(part);
                if link(&fs::symlink_metadata(&path)?) {
                    return Err("linked directory".into());
                }
            }
        }
        let mut rows = Vec::new();
        for item in fs::read_dir(path)? {
            let item = item?;
            let Ok(name) = item.file_name().into_string() else {
                continue;
            };
            if matches!(name.as_str(), ".gitignore" | ".ignore" | ".efesmapignore") {
                let meta = item.metadata()?;
                if link(&meta) || !meta.is_file() || meta.len() > 2_000_000 {
                    return Err("unsupported ignore file".into());
                }
                rules
                    .update(rel.as_bytes())
                    .update(&[0])
                    .update(name.as_bytes())
                    .update(blake3::hash(&fs::read(item.path())?).as_bytes());
                continue;
            }
            if !allowed(&name) {
                continue;
            }
            let Ok(m) = item.metadata() else { continue };
            if link(&m) {
                continue;
            }
            let stamp = if m.is_dir() {
                0
            } else {
                m.modified()?
                    .duration_since(UNIX_EPOCH)
                    .unwrap_or_default()
                    .as_nanos()
            };
            rows.push((name, m.len(), stamp));
        }
        rows.sort_unstable();
        tree.update(rel.as_bytes()).update(&[0]);
        for (name, len, time) in rows {
            tree.update(name.as_bytes())
                .update(&[0])
                .update(&len.to_le_bytes())
                .update(&time.to_le_bytes());
        }
    }
    Ok(Stamp {
        rules: rules.finalize().to_hex().to_string(),
        tree: tree.finalize().to_hex().to_string(),
    })
}
