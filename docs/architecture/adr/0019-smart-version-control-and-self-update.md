# ADR-0019 — Smart version control and self-update for EFES starter

## Status

Accepted

## Decision

Extend `scripts/Apply-Efes.ps1` with a dot-sourced update module (`scripts/EfesUpdate.ps1`), an upstream release descriptor (`efes-release.json`, `schemaVersion: 1`), and a Git-tracked host manifest (`docs/efes/manifest.json`, `schemaVersion: 1`).

Resolve upstream releases via `git ls-remote` with pinned commit SHAs and a local declarative-only archive cache (never executing remote scripts). Classify managed components with a deterministic 7-state 3-way diff (`missing`, `outdated`, `current`, `locally_modified`, `incompatible`, `obsolete`, `unknown`, plus `excluded`), auto-applying only safe `missing`/`outdated` changes while pausing and preserving conflicts, obsolete removals, and unknown host files. Wrap mutations in a journaled backup transaction (`.efes-update-<guid>/`) with post-apply smoke validation and automatic crash recovery.

For v1 bootstrap provenance, an explicitly approved SHA selects a fresh extraction of one release. Keep both persisted schemas at version 1. Derive installed identities from the existing component catalog and observed file hashes, and keep client runtime evidence outside the installed receipt.

The [Windows Codex bootstrap command](../../features/project-bootstrap.md) stages the approved installer from Git and hands off to `Apply-Efes.ps1` in its pinned offline mode. Keeping the command in the runbook lets Codex run it before a checkout exists and lets the fixture test the exact documented invocation. Apply checks actual root write access before creating a transaction or starting recovery. The journal includes newly created directories so recovery can remove them if empty.

The v1 wiring profile stays in the schema-1 receipt and remains active on later updates. Apply derives Graphify and Founder policy exclusions separately from the owner's persistent exclusions. It renders a compact shared rules file and reports any excluded payload it preserved on disk. Optional map generation runs on request through the installed skill.

The [v1 readiness probe](../../features/project-readiness.md) reuses the pinned read-only plan and keeps runtime evidence out of the installed receipt. Its Windows Codex adapter measures discovery and startup context and checks that the active chat is newer than the installation before reporting readiness.

## Consequences

- New and existing projects can inspect (`-DryRun` / `-Mode Check`) and safely update EFES components from one entry point while preserving host code, Git history, custom `AGENTS.md` sections, Founder/project profiles, and intentional exclusions.
- Repeat runs with unchanged inputs stay strict no-ops (`Added=0, Updated=0, Conflicts=0`).
- Zero external package managers or runtime dependencies are introduced. See [self-update.md](../../features/self-update.md).
