# Progress

[Completed sessions and prior open items](./progress-archive.md)

## 2026-12-23 - Project setup documentation

The README now leads with a local checkout, preview and apply. EFES.md provides the agent prompt. HOW-TO-USE.md covers conflicts, maintenance and the historical pinned trial. Tested the quick start with a fresh clone, an empty folder and an existing Git project with custom rules.

## 2026-12-23 - Windows CI repair

Shortened the starter rules to retain the 2,400-byte bootstrap limit. Checkpoint and map helpers now select the first Git executable on PATH. The continuity test reads the checkpoint separately from map diagnostics and budget reports.

The full Test-Efes.ps1 suite passed locally on PowerShell 7 and Windows PowerShell 5.1. A separate continuity test passed with the native mapper unavailable. [Hosted CI](https://github.com/Lnchol/efes/actions/runs/51370506783) passed on both shells at `d00e143`.

## 2026-12-23 - EFES v2.0.0 release

Completed the migration to the native Rust `efesmap` v2.0.0 indexer, removed all legacy code-map files, flags, fixtures, docs, and personal leftovers (`git grep` returns zero legacy matches), and added sandbox-safe workspace-local storage under gitignored `.efesmap/` and `docs/memory/checkpoints/.state/` with fail-closed `git check-ignore`, reparse-point checks, pure-.NET SHA-256 hashing (no `Get-FileHash` dependency in restricted AppContainers), and graceful source-search fallback when an external binary is blocked.

Added Python indentation-scoped callers, Go brace-scoped callers, and YAML/YML key extraction to `efesmap`. Normalized line endings with `.gitattributes` and added `core.autocrlf false` to temporary Git test fixtures to eliminate all CRLF warnings. Fixed two broken documentation links.

Verified:
- `cargo fmt --manifest-path tools/efesmap/Cargo.toml` and `cargo clippy --all-targets -- -D warnings` (exit `0` on `efesmap` and `evren-worker`).
- `cargo test --release --manifest-path tools/efesmap/Cargo.toml` (`1 passed` unit, `3 passed; 1 ignored` CLI) and 10k benchmark (`cold 1.48s`, `query p95 19.96ms`, `daily p95 19.75ms`, `incremental 1.41s`).
- `cargo test --locked --manifest-path tools/evren-worker/Cargo.toml` (`11 passed`).
- `pwsh -NoProfile -File ./tests/Test-Efes.ps1 -WithEfesMap` (`PWSH_FULL=0`, zero warnings).
- `powershell.exe -NoProfile -File ./tests/Test-Efes.ps1 -WithEfesMap` (`WINPS_FULL=0`, zero warnings).
- `pwsh -NoProfile -File ./tests/Test-Efes.ps1 -Scope BootstrapRegression` (`BOOT_REG=0`, zero warnings).
- `pwsh -NoProfile -File ./tests/Test-TokenBenchmark.ps1` (`BENCH_TEST=0`, zero warnings).
- Antigravity fresh sessions 1 and 2 (`AGY1_EXIT=0`, `AGY2_EXIT=0`): `Start-Session.ps1` exited `0` on first tool call, recovered exact marker, saved and re-read checkpoint `STALE=False`, clean `git status`.
- Codex fresh sessions skipped per owner (usage limit). Claude Code remains disabled per owner.

**Next step** Propagate v2.0.0 to downstream projects when requested and re-run Codex fresh-session checks once Codex quota resets.

## 2026-12-29 - Conflict handling, one-phrase install, Rust fixes, and CI

- Conflict detection and resolution: added `ConflictDetails`, `-ResolveConflicts Preserve|Merge|Overwrite`, safe `.gitignore` merging, pure-.NET SHA-256 hashing, `Restore-Efes.ps1` empty-directory pruning, and PS 5.1/AppContainer hardening across scripts and skills.
- One-phrase global setup: added `skills/efes-install/SKILL.md`, `scripts/Install-EfesGlobal.ps1`, and `tests/Test-EfesGlobalInstall.ps1`, and updated `README.md`, `EFES.md`, and `HOW-TO-USE.md`.
- Rust fixes: `efesmap` now skips unreadable walk entries, retries Windows atomic renames, resolves enclosing symbol owners, preserves rank order when truncating search results, falls back when `EFESMAP_HOME=""`, and handles `.py`/`.ps1` `//` and cmdlet caller parsing; `evren-worker` adds a credit underflow check and clears connection state on invalid responses.
- CI and docs: expanded `.github/workflows/ci.yml` to run `Test-EfesGlobalInstall.ps1` under both `pwsh` and `powershell` plus `cargo clippy` and `cargo test` for `efesmap` and `evren-worker`; fixed the broken ADR-0004 relative link in [project-interview.md](../process/project-interview.md).

## 2026-12-31 - Starter logic review

Local PowerShell fixtures at `b4ab77a` reproduced a misleading Overwrite preview (preserve followed by replacement), a conflict without details after Merge, 27 default skills per .agents layout despite the two-skill guidance, and a fresh smart-routing exclusion that left a mandatory startup command pointing to a missing file. No runtime changes. First proposed regression test compares preview actions with actual file changes for each resolution mode.

## 2026-12-31 - Portable setup and local evidence

Implemented [ADR-0028](../architecture/adr/0028-local-evidence.md). Preview and apply share an ordered set of byte changes. Optional approval hashes reject stale plans. Exclusion cleanup and uninstall require a reviewed hash. New interrupted transactions guard newer edits. Added seven profiles, component resolution, local doctor checks, typed checkpoint details, partial host budget estimates, Rust evidence and impact advice, bounded routing and paired benchmark medians.

Local checks passed on PowerShell 7 and Windows PowerShell 5.1, including full starter and global installation suites. Reran Update and Safety after the interrupted recovery guard. Portable, recovery and advice fixtures passed on both shells. Standard wrote 28 files versus 248 for Full. Rust release tests, formatting and Clippy passed. The separate synthetic 10k run measured cold 1.44 s, query p95 19.2 ms, daily p95 18.0 ms and incremental 1.37 s. The token benchmark harness passed. No live savings claim, client rollout or publication. The existing live benchmark requires Python, which is outside this project's permitted workflow. Fresh client verification and real paired measurements remain open.

## 2026-12-31 - efesmap freshness and search

Index schema 3 checks same-day drift, suppresses stale ignore results, excludes its own cache, and invalidates notes whose dependencies left the index. Fixed exact file ranking, accurate result limits, Rust assignment parsing and Rust module references. The PowerShell wrapper reports truncated output. Rebuilt and verified the installed binary and local native copies against source, then exercised local query and Git advice. See [measurements and limitations](../features/efesmap.md#local-measurements).

Both Windows shells passed the full local starter suite with efesmap and the global install checks. Rust release tests passed (16 efesmap tests plus the separately run 10k benchmark). Both crates passed Clippy. EVREN passed 13 local tests and remains disabled. The benchmark reporting harness passed. No live agent performance claim.

Hosted run 52990904541 rejected advice JSON on Windows PowerShell. The wrapper now sends explicit UTF-8 bytes and decodes redirected output with UTF-8. Added legacy code-page roundtrip coverage and a Rust UTF-8 preamble test. Local release tests, Clippy and both shell wrappers passed.

## 2027-01-01 - EVREN on hold

Moved the disabled worker, tests and contract to [the archive](../../archive/evren-worker/README.md). Removed the two CI steps and excluded the prototype from efesmap. Resume only on explicit request.

## 2027-01-01 - EFES v2.1.0 release preparation

Aligned the stable release descriptor, efesmap crate, lockfile and changelog at 2.1.0. Host manifest schema 1 remains supported. The first index refresh rebuilds older efesmap caches.

## Other pending work

The prior pinned bootstrap client trial remains unverified beyond local fixtures. See the [earlier handoff](../features/efes-v1-release-candidate.md) before any further publication changes.
