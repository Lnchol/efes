# Graphify-first discovery

[Approved rollout plan](https://chatgpt.com/space/page_e34d97730ddc8191875d44ff40b25426)

## Setup contract

Apply Efes to the chosen project. Report Graphify availability separately from the local map status. The default run probes for the CLI and builds locally when it can. If the CLI is missing, offer the official standalone package. Only an accepted offer passes the install switch to the helper. Use an existing uv or pipx and verify the executable in the same session. If installation is declined, blocked, or unsuccessful, keep the project usable with a pending map.

New rules load the Graphify policy from AGENTS.md. Claude Code uses a native import. The setup assistant identifies compatible custom files after reading the current rules and passes their paths to the helper. The helper checks ordinary file types and preserves conflicting or uncertain content. Repeat application adds the policy only once.

## Coding contract

Start every coding task with one bounded Graphify query when the local map is usable. A usable map has index entries for this project and no known unindexed source changes. If freshness cannot be established, refresh safely or use targeted search. Treat the map as an index and verify important relationships in source. Reuse confirmed paths and symbols when briefing workers. Smart Routing owns role, model, and effort selection.

## Checks and rollout

1. Check setup with the CLI absent, accepted installation with an available manager, install failure, a blank project, repeat runs, compatible custom rules, and conflicts. Keep generated output local and out of Git.
2. Test build, refresh, query, and fallback against real Graphify. Smoke-test startup discovery in fresh Codex, Antigravity, and Claude Code sessions.
3. Compare fresh, inline Codex sessions on paired tasks. Fix the source snapshot, model, effort, acceptance checks, and task mix before testing. Include known-file work, a cross-file trace, an index miss, and a stale or missing map. Keep the baseline on targeted source search. Record combined model input and output, cache use, correctness, and elapsed time. Track indexing time separately. Include worker token totals in delegated results only when every participant is measured.
4. Require equally correct results and lower combined model tokens across the fixed mix before calling the rollout ready. Report individual regressions and which clients were measured.

See the [measured rollout result](./graphify-first-benchmark.md).
