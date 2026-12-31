# efesmap and continuity

Start with the mapper, then audit the full upgraded workflow. Use one private index per canonical checkout. Never execute project code to discover relationships. Treat query matches as leads. Verify locations in source. Ignore secrets, generated output, dependencies, symlinks and ignored paths. Fail closed on invalid state.

## Contract

The [local evidence extension](./reliable-efes.md#working-with-evidence) adds `remember`, `recall`, `forget` and `advise` to the base commands below. Rebuild the trusted binary to enable these commands.

Run efesmap in the target directory. Commands are index, daily, status, query TERM, impact TERM and text TERM. Emit schema 1 JSON. Report relative paths and one-based lines. Bound results and graph traversal. Distinguish heuristic relationships. A busy writer must leave the last good index readable. Use local dates and direct search when unavailable. No Python.

## Upgrade and memory

Keep project decisions in docs/memory. Store private structured checkpoints outside Git (preferring gitignored `docs/memory/checkpoints/.state/` when confirmed ignored or non-Git, falling back to `LocalApplicationData`), scoped to checkout and branch. Back up managed edits before migration and guard restoration against subsequent edits. Preserve unknown or diverged content. Test repeat runs, failures, cross-project isolation and source fallback.

## Operating the map

From the reviewed EFES checkout run `./scripts/Install-EfesMap.ps1` with Rust and Cargo installed. Client setup installs wrappers by default. In a project root run the following checks.

```powershell
& ./.agents/skills/efes-code-map/Update-CodeMap.ps1 -Daily
& ./.agents/skills/efes-code-map/Query-CodeMap.ps1 -Query AGENTS.md
& ./.agents/skills/efes-code-map/Query-CodeMap.ps1 -Query Get-EfesUpdatePlan -Impact
```

Project instructions request daily refresh and checkpoint restore. Clients must read those instructions and allow local commands. The wrapper waits up to one second on daily runs. When a refresh continues in the background or a restricted sandbox blocks the local binary, search source directly. The index is private per canonical root under gitignored `.efesmap/` (or `LocalApplicationData/.efesmap` when unignored in Git).

Index schema 3 rebuilds older caches on the next daily or explicit index command. The CLI response schema remains 1. Daily checks compare names, file lengths, modification times and local ignore rules in previously visited directories. They refresh on ordinary same-day edits, additions, removals and renames. Queries flag a changed snapshot and withhold results on ignore-rule drift or inaccessible directories. Explicit indexing verifies content hashes. Use it after metadata-preserving copies or changes to external Git exclusions. Use `-Rebuild` to discard cached entries. The fast check can trigger an extra scan for ignored files. A clean snapshot does not prove complete coverage.

The index checks content hashes, reuses unchanged entries, and respects .gitignore, .ignore, .graphifyignore and .efesmapignore. It skips hidden paths, binary content and files over 2 MB. Exclude sensitive folders explicitly. The filename filters are not a secret scanner.

Use -Text for matching text within indexed files. Smart uses lexical patterns for definitions, headings and references. Advanced builds reverse links on demand, follows at most 32 names, and returns at most 40 results before wrapper truncation. Same-name symbols, dynamic calls, macros and language-specific syntax can produce incorrect or missing links. Confirm the results in source.

## Recovery

Apply reports Transaction.Backup when replacing existing files. Keep this private directory. Preview rollback with `./scripts/Restore-Efes.ps1 -Path <project> -Backup <directory>`. Add -Apply to restore after checking the preview. Recovery checks the project root and file fingerprints and stops on later edits. Custom project rules may remain listed as conflicts after a successful manual merge.

## Local measurements

On 31 December 2026 the 10,000-file release fixture measured 679 ms for initial indexing and 521 ms for one edit. Warm query p95 was 26.3 ms and daily p95 was 25.4 ms over 30 runs. Before same-day checks, the earlier run recorded 1.44 s, 1.37 s, 19.2 ms and 18.0 ms respectively. The extra warm latency buys a current directory snapshot. Results depend on filesystem and machine load.

On 23 December 2026 the 10,000-file synthetic release benchmark took 2.02 seconds for initial indexing and 1.73 seconds for one edit. Across 30 runs, p95 was 21.2 ms for warm queries and 20.7 ms for same-day checks. This measures the CLI, excluding client startup and model latency. Reproduce with `cargo test --release --manifest-path tools/efesmap/Cargo.toml --test cli -- --ignored --nocapture`.
