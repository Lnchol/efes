---
name: specialize-agents
description: Fill or refresh the 4 vendored agent files' project-orientation blocks (.claude/agents/*.md, .codex/agents/*.toml) with this project's real paths, commands, and complexity heuristic. Use after opting into the agent templates, and again whenever the project has changed enough that the agents' orientation has gone stale.
---

# Specialize the agent roster

## When to use

After adopting the optional agent templates, and again whenever the
project's structure drifts enough that `code-explorer`, `fast-task-executor`,
`hard-task-specialist`, or `validation-runner` are working off stale
assumptions (new stack layer, renamed entry points, changed test commands).

## Steps

1. Read the current `## Project orientation` block in each of the 4 files
   (`{{...}}` placeholder or a previous fill).
2. Gather what changed: key entry points, the real
   test/lint/typecheck/build commands, a concrete example of "fast" vs
   "hard" work for this project.
3. Update all 4 files in **both** `.claude/agents/` and `.codex/agents/`
   together — they must stay in sync; one CLI's roster shouldn't know
   things the other's doesn't.
   Preserve access and the shared instruction to follow `AGENTS.md` section 10.
   Do not add fixed model or effort fields: the lead assesses each scoped task
   and selects supported settings at dispatch. Do not modify main-chat defaults.
4. Note the refresh in `docs/memory/progress.md` if it's a meaningful
   update, not for trivial wording tweaks.

## Notes

Fill each selected agent role's orientation before relying on it.
