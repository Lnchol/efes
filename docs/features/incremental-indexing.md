# Incremental repository indexing

EFES wraps the optional local Graphify CLI (`graphify 0.9.120`, `tree-sitter` AST extraction across Graphify's supported languages including PowerShell, Python, C#, JS/TS, YAML, Go, Rust, Java, and C/C++) with content-hash tracking, parser/config invalidation, secret/generated-file exclusions, atomic staged updates, crash recovery, and automatic/explicit clean-rebuild fallback.

## Commands

Run from the project root using the project-local skill directory (`.agents/skills/efes-code-map/` or `.claude/skills/efes-code-map/`):

```powershell
# Incremental update (noop if unchanged; automatic rebuild fallback if needed)
& '.agents/skills/efes-code-map/Update-CodeMap.ps1'

# Force a clean full rebuild
& '.agents/skills/efes-code-map/Update-CodeMap.ps1' -Rebuild

# Machine-readable JSON summary
& '.agents/skills/efes-code-map/Update-CodeMap.ps1' -Json
```

## State ledger and invalidation policy

`Update-CodeMap.ps1` and `Apply-Efes.ps1` (`Initialize-CodeMap`) write `graphify-out/efes-index-state.json` (`schemaVersion: 1`, gitignored inside `graphify-out/`):

- `wrapperVersion`: EFES wrapper schema/logic version (`1`).
- `indexer` / `indexerVersion`: exact `graphify --version` output (e.g., `graphify 0.9.120`).
- `configHash`: SHA-256 over `wrapperVersion`, mandatory EFES exclusions, and normalized `.graphifyignore` + `.gitignore` contents.
- `files`: sorted map of non-Markdown, non-excluded source files -> `{ sha256, length, mtimeUtcTicks }`.

### Invalidation rules

| Condition | Freshness (`Query-CodeMap.ps1`) | Action (`Update-CodeMap.ps1`) |
| --- | --- | --- |
| No content, version, or config change | Fresh | `Mode = 'noop'`, `ReparsedCount = 0` (no Graphify call) |
| Touch-only mtime bump (identical SHA-256) | Fresh (no false stale) | `Mode = 'noop'`, `ReparsedCount = 0` |
| Markdown-only edit (`*.md`) | Fresh | Ignored by code index |
| File added, modified, deleted, or renamed (same SHA-256) | Stale | Staged `graphify update . --force` reusing `cache/ast/` for unchanged files |
| `indexerVersion`, `wrapperVersion`, or `configHash` (`.graphifyignore`/`.gitignore`) changed | Stale | Automatic clean staged `graphify extract . --code-only` rebuild |
| Missing/corrupt `graphify-out/` or `efes-index-state.json` | Stale / Unavailable | Automatic clean staged rebuild |
| Post-update check finds any deleted, old-renamed, or excluded path in `graph.json` or `manifest.json` | Rejected before commit | Automatic fallback to clean staged rebuild |
| `-Rebuild` passed | N/A | Forced clean staged rebuild |

Legacy maps without `efes-index-state.json` remain queryable via `Query-CodeMap.ps1`'s backward-compatible `manifest.json` mtime check.

## Secret and generated-file exclusions

Mandatory exclusions are seeded in `.graphifyignore` by `Apply-Efes.ps1` **and** enforced in code (`Test-EfesExcludedPath` in `GraphifyCli.ps1`) for both Git and non-Git repos:

- **Secrets:** `.env`, `.env.*` (except `.env.example`), `*.pem`, `*.key`, `*.p12`, `*.pfx`, `**/*.local.json`
- **Generated / vendor / tool state:** `.git/`, `.agents/`, `.claude/`, `graphify-out/`, `.efes-map-*/`, `docs/memory/checkpoints/`, `node_modules/`, `vendor/`, `.venv/`, `venv/`, `__pycache__/`, `dist/`, `build/`, `out/`, `target/`, `coverage/`, `.cache/`, `.tmp/`

## Atomic updates and crash recovery

1. `Update-CodeMap.ps1` never mutates live `graphify-out/` in place. Incremental updates copy `graphify-out/` (including `cache/ast/`) into a sibling `.efes-map-stage-<guid>/graphify-out` folder and run Graphify with `GRAPHIFY_OUT` pointed at staging.
2. Staged `graph.json` and `manifest.json` must pass node/link/manifest invalidation validation before commit.
3. Commit moves live `graphify-out/` to `.efes-map-backup-<guid>`, moves staged output into `graphify-out/`, and removes backup and staging folders. If the move throws, the backup is restored immediately.
4. On every `Update-CodeMap.ps1`, `Query-CodeMap.ps1`, or `Apply-Efes.ps1` run, `Repair-EfesInterruptedMapSwap` removes leftover `.efes-map-stage-*` folders and restores a valid `.efes-map-backup-*` if a crash left `graphify-out/` missing or incomplete.

## Measured runtime comparison (2026-12-02)

Measured wall-clock times with `graphify 0.9.120` on Windows:

| Repository | Operation | Mode | Reparsed / Unchanged | Elapsed |
| --- | --- | --- | --- | ---: |
| EFES checkout copy (49 non-`.md` files) | Initial cold build (`-Rebuild`) | `rebuild` | 49 / 0 | 4.510 s |
| EFES checkout copy (49 non-`.md` files) | Zero-change check (`Update-CodeMap.ps1`) | `noop` | 0 / 49 | 0.539 s |
| EFES checkout copy (49 non-`.md` files) | 1-file edit (`scripts/Apply-Efes.ps1`) | `incremental` | 1 / 48 | 2.910 s |
| EFES checkout copy (49 non-`.md` files) | Warm clean rebuild (`-Rebuild`) | `rebuild` | 49 / 0 | 2.932 s |
| Click 8.3.1 fixture ([graphify-client-evaluation.md](./graphify-client-evaluation.md)) | Cold build vs single-file refresh | `extract` vs `update` | — | 6.37 s vs 4.18 s (-34.4%) |

**Takeaway:** Zero-change verification cuts runtime by **88.0%** vs cold build (`0.539 s` vs `4.510 s`) with zero Graphify startup. On small repos (~49 files), Python/Graphify CLI startup and graph serialization (~2.4–2.9 s) dominate 1-file incremental updates; larger repos (like Click) see larger wall-time savings while unchanged files retain their cached AST hashes (`cache/ast/`).
