# Token-cost and correctness benchmark

## Question

Reports include paired medians and a separate `targetsMet` field. This requires complete positive measurements on both-correct pairs, the original guardrails, at least 20% median token savings and at least 15% median elapsed-time savings. A passing harness test alone provides no evidence of live savings.

Measure whether EFES's context workflow saves model tokens on implementation tasks while preserving correctness. The benchmark compares the whole workflow on one client. Each scheduled session has a task, arm, order, and repetition fixed before scoring.

See [efesmap](./efesmap.md) for the local Rust indexer contract and measurements.

## Run on Windows

Use PowerShell 7.3+, Windows PowerShell 5.1, Git, uv, and an authenticated Codex CLI. efesmap is optional. The runner fetches the pinned public Click snapshot and uses its uv lockfile for the Python 3.13 environment and pytest. Use a short local output path. Supply a previously prepared Click checkout and Python executable together to reuse them.

```powershell
pwsh -NoProfile -File ./tests/Test-TokenBenchmark.ps1
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Mode Verify -Root "$env:TEMP/eb-verify"
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Root "$env:TEMP/eb-run"
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Mode Report -Root "$env:TEMP/eb-run"
```

`Verify` makes no model calls. Expect all four independent judges to fail for their specified reason at the starting state, then pass after applying their reference patches. This also runs the pinned regression suites. The existing `Test-Efes.ps1 -WithEfesMap` command separately exercises real efesmap setup on both PowerShell editions.

`Run` starts exactly 16 model task sessions, subject to infrastructure availability. The default matched budget is 600 seconds. The selected CLI's resolved server build and effective token cap can be unavailable. Budget overrides, selected model and reasoning effort are captured in the run metadata. Before scoring, the runner uses the same workspace-write settings to verify an actual marker created through PowerShell. It also checks a local script invocation and probes a ready index if available. A failed write preflight stops the schedule. The runner reports this model usage and setup time separately. An additional diagnostic trace summary can be supplied with `-PreflightPath`. Both arms use the same Windows sandbox implementation through `-WindowsSandbox`, which defaults to `unelevated`, and the same PowerShell editing instruction. A denied query remains an observed outcome.

`Report` uses saved run metadata and rows without rerunning a model or test. Absent rows appear as not run. Use a new directory for each run. Keep full transcripts, candidate patches, attempt repositories, and test checkouts local in the run directory. The CSV-like report, raw usage and test rows, and frozen metadata can be retained separately after checking for local paths and sensitive output.

## Experimental controls

- The manifest pins EFES and Click, two tasks per repository, and the two files required for each task. The prompt, starting source tree, model, effort, budget, authorization mode and independent graders match within each pair. The two repetitions reverse arm order. Fresh sessions can still share provider prompt caches.
- Source archives use consistent line endings. Each task receives a scratch-only, parentless Git commit for its seeded source so an agent cannot solve the regression by inspecting its previous Git revision. The start tree is verified before applying arm guidance. Scored patches never land in either original checkout.
- The baseline uses conventional instructions and targeted source search. Its EFES configuration includes the historical eager decision-note read as part of the startup comparison. The optimized arm uses the navigation skill and repository map, a single eligible map probe with fallback, and a compact checkpoint in the resume fixture. The two resume arms expose the same prepared facts. No upstream checkpoint-generation turn is measured.
- The ready and stale efesmap fixtures are verified from the host independently of whether the agent can execute the query. A host hit does not establish an in-agent hit. The context overlays, raw version identifiers, ordering, and fixture hashes are recorded in metadata.
- Scope checks require both a production change and a newly added regression assertion in the existing test style. The task oracle independently verifies the required behavior. The runner copies the candidate production file to a fresh grader checkout and runs the task oracle and pinned upstream suite. It then copies the candidate's tests and reruns the checks. The grader scripts are kept outside the agent checkout. The local execution sandbox is not a confidential test store. The graders execute candidate code under the harness host account in their own checkout and temporary directory.
- The report uses per-metric denominators. Missing or partial telemetry is explicit and failures remain in the scheduled correctness denominator. Completed pair totals and the both-correct subset are visible independently. The recommendation requires every optimized session to pass, complete matched total-token telemetry, and a reduction in both all-pair and both-correct totals.

## Artifacts and costs

`run.json` contains the schedule, versions, setup measurements, rate assumptions, and fixture fingerprints. `runs.jsonl` contains task and arm status, raw input/cached/output counters, wall time, observed paths and test commands, map outcomes, and independent test results. `summary.md` and `summary.json` are generated from those two files. File reads are best-effort command-trace observations. The CLI may inject instructions or read files indirectly without exposing those paths in its trace.

Optional `-RatesPath` is a JSON rate card with `model`, `date`, `source`, `currency` and nonnegative per-million `input`, `cached`, and `output` rates. Rates apply to uncached input, cached input, and output respectively. Subscription usage is not an invoice. Per-arm setup time includes index creation where applicable. The report also shows an amortization example for reusing an index across ten tasks. Reuse depends on map freshness and local conditions.

A four-task sample can support a bounded Codex result. Cross-client generalization, component attribution, and live checkpoint-generation overhead are outside this run.
