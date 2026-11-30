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
