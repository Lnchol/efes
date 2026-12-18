# AI session protocol

The ritual every agent (and human) follows so that work survives handoffs.
This file is the **canonical** copy — `AGENTS.md` §2 and `skills/wrap-session`
point here; if the ritual changes, change it here.

## Start of session

1. Read `AGENTS.md` (rules, stack, repo map).
2. Read `docs/memory/context.md` — current working state and tribal knowledge.
3. Read `docs/memory/progress.md` — what's done / in progress / next.
Then read relevant decisions or archived progress only when the task needs them.

Reuse the optional skill shortlist in project context when resuming. Follow [Project skill selection](../../skills/smart-routing/SKILL.md#project-skill-selection) when the task or relevant project context changes.

## During the session

- Follow the `workflow.md` loop: READ → SPEC → TEST → PLAN → BUILD → VERIFY → RECORD → COMMIT.
- Open an ADR the moment an architecture/tech decision is made.
- Keep changes inside module boundaries; don't break contracts.
- **Keep `AGENTS.md` stable.** It is read (and prompt-cached) at the start of
  every session — churn there breaks the cache and re-bills the whole file.
  Session-to-session state belongs in the memory bank; change `AGENTS.md` only
  for real rule changes.

## End of session

1. Update `docs/memory/progress.md` — newest entry on top, dated, with the
   **Next step** clearly stated.
2. Keep open work, verified status, and next actions in `progress.md`. Move completed narrative to the top of `docs/memory/progress-archive.md` and preserve the original entries. Measure the total file bytes of `AGENTS.md`, `context.md`, and `progress.md` when the startup set changes.
3. Update `docs/memory/context.md` if the working state or open questions changed.
4. Append to `docs/memory/decisions.md` if a decision was locked (link the ADR).
5. **Keep the thin wrappers pure pointers** (`CLAUDE.md`, `README.txt`,
   `.cursor/rules/*`): they carry no rule content, so a rule change in
   `AGENTS.md` needs no re-sync — if one has grown a rule summary, strip it
   back to a pointer. In the skeleton repo, also re-sync the `README.md` trees
   when the file layout changed.
6. Run the Definition of Done gate for anything you're calling complete.
7. **Do not commit** unless the user asked.

## Mid-task handoff and task checkpoints

Use compact local task checkpoints when handing off unfinished work across sessions, context-window pressure, or agent/provider switches. Keep durable project history in `docs/memory/progress.md` and `decisions.md` — never duplicate them into a parallel store.

### Triggers

- **Write or update a checkpoint only on:** (1) explicit user request (handoff, checkpoint, switch session/agent), (2) host-signaled context-window pressure (use existing host signals only; never add an extra model call per message), or (3) pausing an unfinished multi-step task at a meaningful milestone.
- **Do not write a checkpoint** for routine single-turn tasks or already-completed small changes.
- **On resume:** load only the single checkpoint matching the resumed task.

### Storage and safety

- Store checkpoints at `docs/memory/checkpoints/<task-slug>.md` (gitignored via `/docs/memory/checkpoints/`).
- In a Git repository, verify `git check-ignore -q docs/memory/checkpoints/` before writing. If unignored (e.g., a repo with a custom `.gitignore`), warn the user and ask before writing.
- Never write secrets, tokens, `.env` values, PII, repeated `AGENTS.md` text, full chat transcripts, or large code excerpts.

### Schema (`schema_version: 1`, target <= 2,500 bytes)

```markdown
---
schema_version: 1
task: <short-slug>
updated_utc: <YYYY-MM-DDTHH:MM:SSZ>
repo: <repo-name>
branch: <branch-or-detached>
revision: <short-git-sha>
working_tree: <clean | dirty (N files)>
source_agent: <client/model if known>
---

# Task checkpoint: <short title>

## Objective
<1-2 sentences: intended outcome and scope boundary>

## Current state
- **Done (verified):** <completed work>
- **In progress:** <active step>

## Relevant references
- `path/to/file` (`Symbol`, lines X-Y) — <why it matters>

## Decisions & constraints
- <locked choice or user constraint; link ADR/spec rather than repeating>

## Verification status
- **Verified locally:** `<command>` -> exit `<code>`, `<key result>`
- **Reported / unverified:** <claims not re-run or skipped checks + reason>

## Blockers & open risks
- <unresolved issue, dead end not to repeat, or `None`>

## Next action
<single concrete next step for the receiving session/agent>
```

### Resume and stale-state verification

1. Run `git rev-parse --abbrev-ref HEAD`, `git rev-parse --short HEAD`, and `git status --short`. If `branch` or `revision` differs from frontmatter (or unexpected working-tree edits exist), flag the checkpoint **stale** and inspect the diff before editing.
2. Verify cited paths and symbols exist on disk before modifying them.
3. Preserve existing user edits, constraints, and unresolved blockers. Treat prior `Verified locally` entries from `source_agent` as reported/historical until re-run if relevant files changed since `revision`.
4. When the task completes, record the concise outcome in `docs/memory/progress.md` (and `decisions.md` if a decision locked) and delete `docs/memory/checkpoints/<task-slug>.md` so stale checkpoints and recursive summaries do not accumulate.
