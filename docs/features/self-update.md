# Smart Version Control and Self-Update

One bootstrap entry point ([scripts/Apply-Efes.ps1](../../scripts/Apply-Efes.ps1), backed by [scripts/EfesUpdate.ps1](../../scripts/EfesUpdate.ps1)) handles fresh installs, dry-run/plan checks, safe incremental updates from EFES's canonical upstream (`https://github.com/Lnchol/efes.git`), legacy adoption, and transactional rollback without touching the host project's Git history or source code.

## Release metadata and installed manifest

- **Upstream release descriptor ([efes-release.json](../../efes-release.json), `schemaVersion: 1`):** Declares EFES's own `version`, canonical `repository`, `minHostManifestSchema` / `maxHostManifestSchema`, `breaking` flag, and channels (`stable` -> `vX.Y.Z` SemVer tags excluding prereleases; `main` -> `refs/heads/main`). Keeps EFES's version strictly separate from the host project's Git version.
- **Host installed manifest (`docs/efes/manifest.json`, `schemaVersion: 1`, Git-tracked):** Records pinned `upstream` (`repository`, `channel`, `ref`, `version`, `commit`), `profile` (`projectIntent`, `founderEnabled`, `excludedComponents`), and `components` (per-component `ownership`, `version`, and LF-normalized SHA-256 `base` file hashes).
- **Legacy installs without a manifest:** Conservatively matches existing files against known stock hashes. Unrecognized files are classified `unknown` and preserved byte-for-byte without guessing ownership.

## Commands

```powershell
# Fresh install (local checkout, offline by default)
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Goal '<goal>' -ProjectIntent commercial_product

# Dry-run update plan against latest compatible stable release tag (zero writes)
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Channel stable -DryRun

# Apply safe updates from explicit channel or pinned tag/commit
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Channel main
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -Ref v1.1.0

# Exclude specific components persistently in docs/efes/manifest.json
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<project>' -ExcludeComponents 'skill:remotion-best-practices'
```

## 7-state component diff and 3-way policy

| State | Meaning | Action during `-Mode Apply` |
| --- | --- | --- |
| `missing` | Component not installed locally | Install automatically |
| `outdated` | `local == base` (or known legacy stock) and `base != upstream` | Update automatically with transactional backup |
| `current` | `local == upstream` | No-op (zero writes) |
| `locally_modified` | `local != base` and `base != upstream` | Pause & preserve byte-for-byte; report in `Conflicts` and `UpdatePlan` |
| `incompatible` | `schemaVersion` out of bounds or `breaking: true` without `-AllowBreaking` | Block update cleanly with zero writes |
| `obsolete` | Managed component in `base` manifest removed upstream | Pause; never auto-delete without explicit confirmation |
| `unknown` | Pre-existing file with no manifest entry and unrecognized hash | Preserve byte-for-byte |
| `excluded` | Listed in `profile.excludedComponents` | Skip cleanly on install and update |

## Provenance, caching, and transactional rollback

- **Provenance & zero remote execution:** Upstream resolution runs `git ls-remote`, pins the resolved commit SHA, caches extracted declarative trees under `$env:TEMP/efes-upstream-cache/trees/<sha>/` (zero re-download for unchanged commits), and extracts **only** `efes-release.json`, `templates/project/`, and `skills/` via `git archive`. Upstream scripts are never executed.
- **Transactional safety:** Before mutating files, `Apply-Efes.ps1` creates `.efes-update-<guid>/journal.json` and backs up original bytes. Post-apply smoke checks validate written paths, `docs/memory/project.json`, and `docs/efes/manifest.json` before committing. Any write/validation error or interrupted run automatically rolls back backed-up files and removes half-added files on next invocation.
- **Limitations:** No `v*` SemVer Git tag is currently published on `origin` yet (`-Channel stable` reports this cleanly while `-Channel main` and local mode work immediately). Pushing or tagging upstream releases and committing/pushing host repositories remain strictly manual/user-authorized actions.
