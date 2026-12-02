# Graphify evaluation for Codex and Claude Code

## Release and scope

The evaluation uses Graphify Labs `graphifyy==0.9.120`, published from `16127eb30892f997d758efdd894e5e04264edbbb`. The release declares Apache-2.0 and requires Python `>=3.11.5,<3.15`. The installed `NOTICE` identifies earlier contributions retained under MIT and bundles both licenses. The existing uv installation supplied `graphify.exe` and the executable reported `graphify 0.9.120`. [PyPI release, hashes, and provenance](https://pypi.org/project/graphifyy/0.9.120/)

Graphify indexes public fixture source locally with `extract --code-only`. Normal `update` and bounded `query` were exercised on the pinned version. The EFES wrapper disables auto-refresh and query logging, checks the map and its freshness, and emits bounded source references. The client can then verify the references in source. The hosted agent sessions still send selected context to their respective providers. [Upstream CLI documentation](https://docs.graphify.com/open-source/configuration/cli)

## Reproduce the comparison

Use PowerShell 7.3+, Windows PowerShell 5.1, Git, uv, and the pinned Graphify executable on `PATH`. The harness prepares the pinned Click checkout and Python 3.13 test environment using Click's lockfile. Reuse an existing installation when it matches the pin. If a separate Graphify installation is required, review the release and install `graphifyy==0.9.120` in an isolated uv tool directory. The harness resolves the `graphify` executable on `PATH` and rejects a different release for this profile.

```powershell
pwsh -NoProfile -File ./tests/Test-TokenBenchmark.ps1
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Mode Verify -Profile Graphify -Root "$env:TEMP/eg-verify"
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Profile Graphify -Client Codex -Model gpt-5.6-sol -Effort low -Root "$env:TEMP/eg-codex"
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Profile Graphify -Client Claude -Model sonnet -Effort low -Root "$env:TEMP/eg-claude"
pwsh -NoProfile -File ./benchmarks/token-cost/Run-Benchmark.ps1 -Mode Report -Root "$env:TEMP/eg-codex"
```

Use fresh run directories. Pass `-ClickSource` and `-Python` together to reuse the checkout and `.venv/Scripts/python.exe` from `Verify`. Claude requires a signed-in CLI and an explicit model selection. Use an exact model ID if the account exposes one. The `sonnet` alias above selects a model at launch and should be recorded as an alias when the CLI does not expose a resolved ID. Both arms use the same permission settings within a client. The run stops before scoring if the client cannot write, run a test command, and return a single ready-map hit. [Claude Code CLI reference](https://code.claude.com/docs/en/cli-reference)

The baseline uses targeted source search. The indexed arm gets shared project guidance plus one bounded probe and a source fallback rule. Both arms use the same task prompt, repository snapshot, model selection, effort, timeout, and independent grader. Claude loads the shared guidance through `CLAUDE.md` with `@AGENTS.md`. Codex loads `AGENTS.md` directly. The second repetition reverses arm order. No cross-provider token comparison is used for the recommendation. [Claude Code project instructions](https://code.claude.com/docs/en/memory)

Total tokens include all processed input and output tokens. Uncached-plus-output excludes cache reads. Claude input also includes cache writes, which are kept as a separate field. The harness leaves Claude currency pricing out because the existing rate card does not distinguish cache writes. [Claude input token accounting](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)

The [source and grader manifest](../../benchmarks/token-cost/manifest.json) pins EFES at `08c5cc7166299900537746c7b756803757a6e59a` and Click at `1d038f270701498433cb432f54db89f95f07a845`. The [Graphify profile manifest](../../benchmarks/token-cost/graphify-manifest.json) assigns two ready tasks, one stale task, and one absent-map task. The harness keeps reference patches and graders outside the agent checkout. It writes source, prompt, and harness fingerprints to local run artifacts. The standalone host checks also exercise a deliberate query miss on each ready map.

Grading runs the submitted source and tests in scratch copies under the harness host account. This is the existing benchmark's trust boundary. For untrusted submissions, use a separate restricted execution environment. Keep `run.json`, `runs.jsonl`, and the session traces together if you want to recheck navigation order from raw evidence with `-Mode Report`.

## Host verification on 2026-12-02

| Fixture | Independent judge before / after reference fix | Host map outcome | Cold build s | Host probe s | Refresh s |
| --- | --- | --- | ---: | ---: | ---: |
| `efes-preserve` | Expected failure / pass | Hit | 2.10 | 1.19 | 1.75 |
| `click-defaults` | Expected failure / pass | Hit | 6.37 | 1.25 | 4.18 |
| `click-cleanup` | Expected failure / pass | Stale | 5.92 | 0.48 | — |
| `efes-skip-map` | Expected failure / pass | Absent | — | 0.42 | — |

All four reference fixes passed their pinned repository suites. The ready maps returned useful source references after refresh. Timings are wall-clock measurements from one verification pass. Graphify was already installed, so a first-time installation time is unavailable.

## Optional integration and removal

In a disposable project, use EFES's setup and [code-map skill](../../skills/efes-code-map/SKILL.md) with the verified CLI. Start with one focused probe using the project's wrapper. Keep `graphify-out/` ignored, verify relevant paths in source, and use targeted search when the map cannot narrow the task. Test the actual command in each client's normal permission mode before relying on it. The benchmark uses the same explicit wrapper path in both clients and keeps all benchmark settings in the scratch copies.

The evaluation creates no persistent project integration. Remove the disposable run directory when its traces are no longer needed. For a manually enabled trial, remove the trial's Graphify instruction and helper files when they are trial-owned, and retain any project-owned guidance. Remove a separate tool installation through the environment that created it.
