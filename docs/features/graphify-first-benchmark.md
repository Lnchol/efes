# Graphify-first benchmark

See the [Graphify-only client evaluation](./graphify-client-evaluation.md) for the later paired implementation study. This page records the original blocked-query pilot.

The rollout remains unverified. The Codex command policy rejected the Graphify wrapper in the measured runs, so the agents fell back to source search. Across three task pairs with equivalent answers, the attempted Graphify startup and fallback used **492,518 total model tokens** and targeted search alone used **256,061**, a 92.3% increase. Uncached input plus output was 47,078 and 39,869, respectively. These figures measure the blocked workflow. Successful queries need their own token measurement.

## Method

Run the cases inline in independent Codex CLI 0.146.0 sessions with GPT-5.6-Sol at low effort. Both arms used the same Click 8.3.1 source revision and read-only shell access. The Graphify arm attempted the tuned startup rule under the same read-only permission policy. The baseline used targeted source search, with the previous optional code-map skill so the current skill could not steer the control to Graphify. Tool traces show no graph query in any selected baseline. Alternate which arm runs first across the four cases. [Click source snapshot](https://github.com/pallets/click/tree/1d038f270701498433cb432f54db89f95f07a845)

Add `input_tokens` and `output_tokens` from `turn.completed.usage`. Total input includes cached input. Include preparation, tool outputs, and retries in the session totals. Use one run per arm and check the answer against the source. The separate local Graphify 0.9.120 build indexed 2,176 nodes in 6.54 seconds. [Codex CLI usage telemetry](https://learn.chatgpt.com/docs/non-interactive-mode)

## Results

| Task | Targeted tokens | Attempt and fallback tokens | Targeted elapsed | Attempt and fallback elapsed | Correctness |
| --- | ---: | ---: | ---: | ---: | --- |
| Known-file lookup | 37,050 | 163,807 | 17.1 s | 41.1 s | Both met the task checks |
| Cross-file Bash completion trace | 161,324 | 189,960 | 47.8 s | 61.3 s | Both met the task checks |
| Exact error label | 57,687 | 138,751 | 23.3 s | 41.2 s | Both met the task checks |
| Missing map and source fallback | 113,843 | 246,629 | 44.4 s | 82.6 s | Baseline omitted source citations |
| **Comparable total** | **256,061** | **492,518** | | | Three pairs |

The task checks required the `strip_ansi` call for a known symbol, the environment and dispatch chain for Bash completion, the error trigger and plural selection, or the three captured streams and their result fields with source citations. The missing-map baseline gave the expected stream names but failed to cite available source. A retry hit the account usage limit. Its pair is excluded from the comparable total.

This pilot measures inline Codex on one repository. Earlier exploratory runs included contaminated controls and a capacity error. Direct PowerShell tests verified successful graph queries outside the measured Codex pilot. Antigravity loaded the project skill and attempted the query. Its headless session could not request command permission. Claude Code sign-in was expired, so its live startup remains unverified. Delegated token usage was outside the inline pilot.

The later [startup context change](./startup-context.md) reduces the required Markdown payload. It has its own byte measurement. Recheck end-to-end token usage before making a rollout claim for the new startup policy.
