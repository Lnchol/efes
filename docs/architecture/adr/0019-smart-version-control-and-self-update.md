# ADR-0019 — Smart version control and self-update for EFES starter

## Status

Accepted

## Decision

Extend `scripts/Apply-Efes.ps1` with a dot-sourced update module (`scripts/EfesUpdate.ps1`), an upstream release descriptor (`efes-release.json`, `schemaVersion: 1`), and a Git-tracked host manifest (`docs/efes/manifest.json`, `schemaVersion: 1`).

Resolve upstream releases via `git ls-remote` with pinned commit SHAs and a local declarative-only archive cache (never executing remote scripts). Classify managed components with a deterministic 7-state 3-way diff (`missing`, `outdated`, `current`, `locally_modified`, `incompatible`, `obsolete`, `unknown`, plus `excluded`), auto-applying only safe `missing`/`outdated` changes while pausing and preserving conflicts, obsolete removals, and unknown host files. Wrap mutations in a journaled backup transaction (`.efes-update-<guid>/`) with post-apply smoke validation and automatic crash recovery.

## Consequences

- New and existing projects can inspect (`-DryRun` / `-Mode Check`) and safely update EFES components from one entry point while preserving host code, Git history, custom `AGENTS.md` sections, Founder/project profiles, and intentional exclusions.
- Repeat runs with unchanged inputs stay strict no-ops (`Added=0, Updated=0, Conflicts=0`).
- Zero external package managers or runtime dependencies are introduced. See [self-update.md](../../features/self-update.md).
