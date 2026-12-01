# General context management and handoff

## Outcome

Make task handoff a general-purpose Efes context-management capability across Codex, Claude Code, and Antigravity — supporting explicit handoff, resuming in a new session, context-window pressure, and switching agents or providers without duplicating `docs/memory/` or adding automatic per-message summarization overhead.

## Scope

- Extend the existing `wrap-session` skill and canonical `docs/process/ai-session-protocol.md` rather than adding a parallel skill or external persistence system. This avoids extra skill-budget pressure and keeps `templates/project/AGENTS.md` unchanged.
- Reuse `docs/memory/` in two tiers:
  - **Durable project state (Git-tracked):** `docs/memory/progress.md`, `context.md`, `decisions.md`, `progress-archive.md`.
  - **In-flight task checkpoints (local, gitignored):** `docs/memory/checkpoints/<task-slug>.md`, excluded via `/docs/memory/checkpoints/` in `.gitignore`.
- Design Chief and other specialties may use the same general handoff skill for multi-step flows, but never own it or activate on unrelated tasks.

## Triggers

- **Write or update a checkpoint only on:**
  1. Explicit user request (handoff, checkpoint, pause, switch session/agent/provider).
  2. Host-signaled context-window pressure (compaction warning or high context usage) — using existing host signals only; never an extra model call per turn.
  3. Meaningful milestone before pausing an unfinished multi-step task.
- **Do not trigger on:** routine single-turn tasks, completed small edits, or every message.
- **Load on resume:** Read only the single `docs/memory/checkpoints/<task-slug>.md` relevant to the resumed task.

## Checkpoint format (`schema_version: 1`)

Target size: **<= 2,500 bytes (~40–65 lines)**. Exclude repeated `AGENTS.md` rules, full chat transcripts, large code dumps, and secrets/tokens/PII.

- **Frontmatter:** `schema_version`, `task`, `updated_utc`, `repo`, `branch`, `revision`, `working_tree`, `source_agent`.
- **Body sections:** `Objective`, `Current state` (done vs in progress), `Relevant references` (path, symbol, lines), `Decisions & constraints`, `Verification status` (`Verified locally` vs `Reported / unverified`), `Blockers & open risks`, `Next action`.

## Stale-state verification and safety

1. Before writing a checkpoint in a Git repo, verify `git check-ignore -q docs/memory/checkpoints/` so temporary WIP state is not accidentally tracked in projects with custom `.gitignore` files; warn and ask if unignored.
2. On resume, compare frontmatter `branch`, `revision`, and `working_tree` against live `git rev-parse --abbrev-ref HEAD`, `git rev-parse --short HEAD`, and `git status --short`. If drifted, flag **stale** and inspect the diff before acting.
3. Verify cited paths/symbols exist on disk before editing; preserve existing user edits and unresolved blockers.
4. Treat prior `Verified locally` results from `source_agent` as historical/reported until re-run if code changed since `revision`.
5. Delete the local checkpoint once promoted to `docs/memory/progress.md` on task completion (prevents recursive summaries and stale clutter).

## Acceptance criteria

- Fresh starter installs ship the updated `wrap-session` in both native skill layouts and seed `/docs/memory/checkpoints/` in `.gitignore`.
- Reapplying the starter auto-upgrades recognized prior `wrap-session` copies while preserving customized handoff skills.
- A fresh session or receiving agent can resume a representative mid-flight task from a compact checkpoint (<= 2,500 bytes) without full chat history, detects stale revisions, preserves constraints/blockers, and distinguishes verified facts from reported claims.
- Routine tasks do not trigger checkpoint writes, and `design-chief` does not activate on unrelated tasks.

## Verification and measurements

### Automated starter suite (2026-12-01)

- `powershell -NoProfile -File ./tests/Test-Efes.ps1 -WithGraphify` (Windows PowerShell 5.1): exit `0`, **19/19 PASS**.
- `pwsh -NoProfile -File ./tests/Test-Efes.ps1 -WithGraphify` (PowerShell 7): exit `0`, **19/19 PASS**.
- `git check-ignore --quiet -- docs/memory/checkpoints/test.md` in this checkout: exit `0`.
- Verified fresh install ships updated `wrap-session` in `.agents/skills/` and `.claude/skills/`, seeds `/docs/memory/checkpoints/` in `.gitignore`, auto-upgrades recognized prior `wrap-session` via fixture (`tests/fixtures/wrap-session-before-checkpoints.md`), preserves custom `wrap-session`, keeps local checkpoints untracked by Git, and detects revision drift when `HEAD` advances.

### Checkpoint size and live resume benchmark (2026-12-01)

Measured in isolated temporary Git checkouts with `codex-cli 0.146.0`, `gpt-5.6-sol` at `low` reasoning effort, `--ephemeral --sandbox read-only --json`, single run per arm.

- **Checkpoint payload:** `1,773 bytes` (37 lines, within the 2,500-byte target) vs `docs/memory/progress.md` (`3,957 B`) + `docs/memory/progress-archive.md` (`15,721 B`) = `19,678 bytes` (-91.0% vs full progress history).

| Arm | Commands | Elapsed | Total tokens | Uncached + output | Outcome |
| --- | ---: | ---: | ---: | ---: | --- |
| `no-checkpoint` | 6 | 98.0 s | 306,569 | 48,649 | Found audit details; lacked prior task blocker context |
| `fresh-checkpoint` | 5 | 99.3 s | 241,410 (-21.3%) | 33,794 (-30.5%) | Verified clean `HEAD`, resolved open blocker, caught shifted line ref, kept reported vs verified split |
| `stale-checkpoint` | 7 | 123.5 s | 331,802 (+8.2%) | 36,122 (-25.7%) | Detected stale revision (`ff4ed29` vs `2847534`), inspected diff, confirmed audit validity |

*Caveats:* Single-run inline pilot on one client (`codex`) and one representative read-only audit task; multi-task and cross-client (Claude Code, Antigravity) telemetry remains for the broader benchmark.
