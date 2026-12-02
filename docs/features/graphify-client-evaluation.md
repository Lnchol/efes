# Graphify evaluation for Codex and Claude Code

## Release and scope

The evaluation uses Graphify Labs `graphifyy==0.9.120` (GitHub `Graphify-Labs/graphify`, commit `16127eb30892f997d758efdd894e5e04264edbbb`, published 2026-11-25). The release declares Apache-2.0 and requires Python `>=3.11.5,<3.15`. The installed `NOTICE` identifies earlier contributions retained under MIT and bundles both licenses (`LICENSE-MIT`). The existing uv installation supplied `graphify.exe` and the executable reported `graphify 0.9.120`. [PyPI release, hashes, and provenance](https://pypi.org/project/graphifyy/0.9.120/)

Graphify indexes public fixture source locally with deterministic `tree-sitter` AST parsing via `extract --code-only` (zero model tokens). Normal `update` and bounded `query` were exercised on the pinned version. Upstream also ships native platform skill installers (`graphify install --platform codex|claude|...`) and an optional local MCP server (`graphify-mcp`), whereas EFES wraps the CLI in `skills/efes-code-map/Query-CodeMap.ps1` and `GraphifyCli.ps1` so auto-refresh and query logging stay disabled, map freshness and reparse-point safety are checked before querying, and output stays bounded. The client can then verify returned references in source. Hosted agent sessions still send selected context to their respective providers. [Upstream CLI documentation](https://docs.graphify.com/open-source/configuration/cli)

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

## Live client evaluation results (2026-12-02)

### Codex paired trial (`eg-codex-4a6bbc`)

Executed with `codex-cli 0.146.0`, `gpt-5.6-sol`, `low` effort, `unelevated` Windows sandbox, `graphify 0.9.120`, and 600 s per-session timeout.

- **Workspace preflight (separate, excluded from task totals):** `write=True`, `test=True`, `host=hit`, `in-agent=hit`; `95,048` input (`75,648` cached), `831` output, `3.076 s` local setup, `34.274 s` agent wall time.
- **Schedule outcome:** All 4 ready-map pairs (8 scored sessions) completed with verified in-agent probes. Session 9 (`click-cleanup` r1 baseline) hit a provider account usage limit (`account-quota`) after writing a patch that passed 4/4 independent checks; the remaining 7 sessions (`click-cleanup` r1 indexed, `click-cleanup` r2 both arms, `efes-skip-map` r1/r2 both arms) were not started.

| Task | Rep | Order | Arm | Status | Correct (strict / sensitivity) | Input | Cached | Output | Total | Uncached+Out | Agent s | Setup s (build / probe) | Known reads | Map host / agent |
| --- | ---: | ---: | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: | --- |
| `efes-preserve` | 1 | 1 | baseline | complete | True / True (6/6) | 527,477 | 484,864 | 5,890 | 533,367 | 48,503 | 151.219 | 0.044 (—) | 13 partial | not-configured / not-attempted |
| `efes-preserve` | 1 | 2 | indexed | complete | True / True (6/6) | 1,041,120 | 990,848 | 9,444 | 1,050,564 | 59,716 | 249.874 | 2.872 (1.649 / 1.127) | 8 partial | hit / hit |
| `efes-preserve` | 2 | 1 | indexed | complete | True / True (6/6) | 774,427 | 725,376 | 7,059 | 781,486 | 56,110 | 172.813 | 2.760 (1.601 / 1.088) | 2 partial | hit / hit |
| `efes-preserve` | 2 | 2 | baseline | complete | True / True (6/6) | 957,060 | 918,272 | 6,885 | 963,945 | 45,673 | 204.579 | 0.054 (—) | 7 partial | not-configured / not-attempted |
| `click-defaults` | 1 | 1 | indexed | complete | False / True (4/4)\* | 798,893 | 747,904 | 5,069 | 803,962 | 56,058 | 138.716 | 7.422 (6.000 / 1.325) | 6 partial | hit / hit |
| `click-defaults` | 1 | 2 | baseline | complete | False / True (4/4)\* | 782,750 | 696,960 | 6,224 | 788,974 | 92,014 | 160.869 | 0.066 (—) | 5 partial | not-configured / not-attempted |
| `click-defaults` | 2 | 1 | baseline | complete | False / True (4/4)\* | 597,501 | 559,616 | 5,812 | 603,313 | 43,697 | 143.518 | 0.056 (—) | 5 partial | not-configured / not-attempted |
| `click-defaults` | 2 | 2 | indexed | complete | True / True (4/4) | 732,671 | 690,944 | 5,609 | 738,280 | 47,336 | 141.109 | 7.614 (6.035 / 1.485) | 6 partial | hit / hit\*\* |
| `click-cleanup` | 1 | 1 | baseline | account-quota | False (4/4 on disk) | N/A | N/A | N/A | N/A | N/A | 161.610 | 0.053 (—) | 6 partial | not-configured / not-attempted |
| `click-cleanup` r1 idx, r2; `efes-skip-map` r1, r2 | — | — | 7 sessions | not run | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A | N/A |

\* In `click-defaults` (path-free prompt), three sessions placed their regression test in `tests/test_commands.py` instead of `tests/test_defaults.py`. Sensitivity re-grading (`scope-sensitivity/*.json`) confirmed all four `click-defaults` submissions failed on the seeded tree (`exit 1`) and passed all 4/4 independent judge and pytest checks; commit `df97aa1` subsequently codified `alternateTests: ["tests/test_commands.py"]` in `benchmarks/token-cost/graphify-manifest.json`.
\*\* Under `df97aa1`'s stricter standalone-command trace audit (`Update-GraphifyTraceEvidence`), `efes-preserve` r1/r2 and `click-defaults` r1 indexed verified `mapFirst=True, directGraphAccess=False, outcome=hit`. In `click-defaults` r2 indexed, `Query-CodeMap.ps1` returned real hits (`tests/test_defaults.py:44`, `src/click/core.py:699`) as the first navigation step (`mapFirst=True, directGraphAccess=False`), but the agent bundled three `Get-Content` skill reads into the same shell command, causing the stricter standalone-command parser to classify it as `unknown`; `df97aa1` updated `benchmarks/token-cost/Graphify.ps1` to require an isolated probe command.

#### Paired aggregates across the 4 completed ready-map pairs

- **Correctness:** `2/4` baseline vs `3/4` indexed under original strict file scope (`0` matched regressions); `4/4` baseline vs `4/4` indexed under sensitivity re-grade allowing `tests/test_commands.py` (`0` regressions).
- **Total tokens (input including cached, plus output):** `2,889,599` baseline vs `3,374,292` indexed (**+16.77%**, `+484,693` tokens).
  - `efes-preserve` (2 pairs): `1,497,312` baseline vs `1,832,050` indexed (**+22.36%**); agent wall time `355.798 s` vs `422.687 s` (**+18.80%**); observed reads `20` vs `10` (partial).
  - `click-defaults` (2 pairs): `1,392,287` baseline vs `1,542,242` indexed (**+10.77%**); agent wall time `304.387 s` vs `279.825 s` (**-8.07%**); observed reads `10` vs `12` (partial).
- **Uncached input plus output:** `229,887` baseline vs `219,220` indexed (**-4.64%**, `-10,667` tokens). Cache warmth can carry across fresh sessions, and one outlier (`click-defaults` r1 baseline at `92,014`) accounts for the entire difference.
- **Agent wall time:** `660.185 s` baseline vs `702.512 s` indexed (**+6.41%**, `+42.327 s`), excluding copy, setup, and grading.
- **Local setup overhead:** `0.220 s` baseline (mean `0.055 s`) vs `20.668 s` indexed across 4 ready arms, including `15.285 s` of cold index builds (mean `3.821 s`: `1.649 s` and `1.601 s` EFES; `6.000 s` and `6.035 s` Click) and `1.088–1.485 s` per host wrapper probe.
- **Blocked-query baseline cross-reference:** In the earlier 2026-11-30 Click pilot where Codex policy blocked `Query-CodeMap.ps1` ([graphify-first-benchmark.md](./graphify-first-benchmark.md)), attempted probe plus fallback increased total tokens by **+92.3%** (`492,518` vs `256,061`) across 3 comparable pairs.

### Claude Code status and blocker (`eg-claude-fb242e`)

- **CLI and harness status:** `2.1.216 (Claude Code)` is installed locally, and the Claude benchmark runner (`benchmarks/token-cost/Claude.ps1`, `CLAUDE.md` `@AGENTS.md` import, scoped `--allowedTools` allowlist, and `stream-json` parser) is implemented and unit-tested in `tests/Test-TokenBenchmark.ps1`.
- **Observed blocker:** `claude auth status` returned `{"loggedIn": false, "authMethod": "none", "apiProvider": "firstParty"}` during `eg-claude-fb242e` and again on re-verification on 2026-12-02. The harness exited with code `2` and started `0/8` scored sessions. No live Claude Code metrics exist yet.

## Measured metrics vs estimates and limitations

- **Directly measured:** Graphify version (`0.9.120`), cold build/probe/refresh wall times, Codex `turn.completed.usage` input/cached/output counters, agent wall time, independent judge and repository regression suite exit codes, and Claude CLI auth state.
- **Derived estimates / scenarios:** Amortizing the observed `3.821 s` mean cold build across 10 tasks without refresh yields `0.382 s`/task (scenario estimate, not a measured multi-task session). Because matched indexed wall time was `+42.327 s` slower than baseline, there is no observed wall-time saving to break even on cold-build cost.
- **Observability and confounding limits:**
  - File reads are command-trace observations (`partial`) and omit automatic instruction injection and indirect reads.
  - Currency cost and resolved backend model version are unavailable.
  - Codex traces showed user-cached Superpowers plugin skills (`~/.codex/plugins/cache/.../superpowers/7.0.1`) loaded into both arms despite `--ignore-user-config`, inflating absolute token counts in both arms (controlled within pairs, but a confounder for absolute overhead).
  - Stale-map and absent-map Codex pairs (`4/8` pairs) were not completed due to provider account quota; live Claude Code pairs (`8/8`) are blocked by sign-in.

## Tradeoffs and Go / No-Go recommendation

**Recommendation: No-Go for default rollout or mandatory dependency in Codex and Claude Code. Keep Graphify strictly optional behind explicit user consent.**

- **Why No-Go now:** Even in the best-case ready-map subset on Codex (4/4 pairs with real in-agent hits and equal sensitivity-graded correctness), the mandatory CLI probe increased total tokens by **+16.77%** and wall time by **+6.41%**, plus `20.67 s` of local index/probe setup. On small-to-medium repositories (`EFES`, `Click`) where `rg` and `docs/architecture/repo-map.md` already locate targets in 1–2 commands, forcing an extra shell turn to run `Query-CodeMap.ps1` rebills the full cached prompt/skill prefix before opening source. When client policy blocks the wrapper, overhead spikes to **+92.3%**. On Claude Code, zero live pairs have been measured because the CLI is signed out.
- **Strengths retained as optional:** Zero-token deterministic local AST indexing (`tree-sitter`), clean freshness/reparse-point safety guards in `skills/efes-code-map/`, and potential help on path-free discovery (in `click-defaults` r2 indexed, the probe pointed directly to `tests/test_defaults.py`).
- **Conditions to revisit rollout (ADR-0012 gate):**
  1. Complete all 8/8 paired Codex sessions (including stale/absent fallbacks) after account quota resets using the `df97aa1` harness (`alternateTests` + standalone probe command).
  2. Sign in to Claude Code (`claude auth login`) and complete all 8/8 paired sessions with an explicit model ID.
  3. Evaluate on a larger multi-module repository (and optionally compare Graphify's local MCP server `graphify-mcp` against the PowerShell CLI wrapper) and require net total-token reduction at equal correctness with zero quality regressions before enabling by default.

## Optional integration and removal

In a disposable project, use EFES's setup and [code-map skill](../../skills/efes-code-map/SKILL.md) with the verified CLI. Start with one focused probe using the project's wrapper. Keep `graphify-out/` ignored, verify relevant paths in source, and use targeted search when the map cannot narrow the task. Test the actual command in each client's normal permission mode before relying on it. The benchmark uses the same explicit wrapper path in both clients and keeps all benchmark settings in the scratch copies.

The evaluation creates no persistent project integration. Remove the disposable run directory when its traces are no longer needed. For a manually enabled trial, remove the trial's Graphify instruction and helper files when they are trial-owned, and retain any project-owned guidance. Remove a separate tool installation through the environment that created it.
