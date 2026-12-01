# Bounded startup context

Read the shared project rules, current context, and active progress at startup. Retrieve decision history and archived sessions when the current task needs them. Keep critical project constraints in the shared rules and put detailed procedures in the matching skill or process guide.

Carry this read order into new Efes projects and recognized starter-owned rules. Preserve customized instructions and existing project history.

Verify the fresh project read order using the starter suite. When moving history, compare the original entries against the archive and measure the byte size of required startup files. Report this as file payload. Model token usage requires a separate measurement.

## Efes measurement

The required startup files went from **18,654 bytes to 8,683 bytes**, a 53.5% reduction. The previous total included `decisions.md`. Six completed progress entries moved to the archive with their original text and the older archive preserved. The totals are on-disk file bytes and exclude model prompts, skill metadata, and tool output.

```powershell
$paths = 'AGENTS.md', 'docs/memory/context.md', 'docs/memory/progress.md'
(Get-Item -LiteralPath $paths | Measure-Object -Property Length -Sum).Sum
```

Keep risk-based routing and the existing two workflow lanes. A short diff can change a critical contract. Use test results and exit status as evidence, and record the reason when an agreed contract or a test defect calls for changing a test.

## 2026-12-01 — Compact AGENTS.md and repository map baseline

Compacted root `AGENTS.md` in place while preserving headings `## 0.`–`## 11.` and `### NEVER`, and moved detailed entry-point symbols, module boundaries, discovery exclusions, and maintenance rules to the on-demand [repository map](../architecture/repo-map.md) (47 lines, 3,847 bytes).

- **Root `AGENTS.md`:** 6,809 bytes (118 lines) -> **5,071 bytes (72 lines)** (-25.5% bytes, -39.0% lines).
- **Required startup files (`AGENTS.md`, `docs/memory/context.md`, `docs/memory/progress.md`):** 11,179 bytes before the edit -> **9,441 bytes** immediately after compacting `AGENTS.md` (before adding the new `progress.md` session entry). These are on-disk file bytes only; live model token savings require separate session telemetry.

### Three-lookup orientation check

Verified that three representative discovery questions resolve in one hop from `AGENTS.md` + `docs/architecture/repo-map.md`:

1. **Starter rule-upgrade logic:** `scripts/Apply-Efes.ps1` (`Set-ProjectInstructions`).
2. **CI test commands:** `./tests/Test-Efes.ps1` and `.github/workflows/ci.yml` (`pwsh` + `powershell`).
3. **Vendored and generated exclusions:** `skills/superpowers/` (vendored v7.0.2), `graphify-out/`, `.agents/skills/`, `.claude/skills/`, `tests/fixtures/`, `.claude/agents/`, `.codex/`.
