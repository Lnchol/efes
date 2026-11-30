# AI session protocol

The ritual every agent (and human) follows so that work survives handoffs.
This file is the **canonical** copy — `AGENTS.md` §2 and `skills/wrap-session`
point here; if the ritual changes, change it here.

## Start of session

1. Read `AGENTS.md` (rules, stack, repo map).
2. Read `docs/memory/context.md` — current working state and tribal knowledge.
3. Read `docs/memory/progress.md` — what's done / in progress / next.
Then read relevant decisions or archived progress only when the task needs them.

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
