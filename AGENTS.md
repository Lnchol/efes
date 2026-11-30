# AGENTS.md — Single Source of Truth

> This is the **canonical** rules file for this repository. Every other agent
> entry file (`CLAUDE.md`, `.cursor/rules/*`, etc.) is a thin pointer to this
> one. **If a rule changes, change it here** — others reference it, never
> duplicate.

## 0. Language policy

Use English in this repository. Conversation with the user may be in any language.

## 1. Project in one sentence

Efes helps Codex, Antigravity, and Claude Code decide what to delegate and choose current, task-appropriate workers. It ships as a project starter.

## 2. Session protocol

**At the start of every session**, read in this order:

1. This file (`AGENTS.md`)
2. `docs/memory/context.md` — current working state
3. `docs/memory/progress.md` — done / in progress / next
Read `docs/memory/decisions.md` when a decision affects the task. Retrieve older sessions from `docs/memory/progress-archive.md` when needed.

**At the end of every session**, update `docs/memory/progress.md` (and
`context.md` / `decisions.md` when relevant). Full ritual in
`docs/process/ai-session-protocol.md`.

## 3. Golden rules

- **Single source of truth:** this file. Thin wrappers everywhere else.
- **Spec before code:** every feature starts from `docs/features/<name>.md`.
- **ADR for every architecture/tech decision:** `docs/architecture/adr/`.
- **Provider independence:** external vendors sit behind interfaces/adapters.
- **Module boundaries:** domains don't import each other; shared contracts live
  in one place. Small, single-responsibility files.
- **Tests are first-class:** every project picks a stack-appropriate test runner
  in Phase 1 and keeps it green. Behavior-changing code ships with tests; in the
  spec lane, write the test first. Details: `docs/process/conventions.md` §Testing.
- **Definition of Done is a gate:** `docs/process/definition-of-done.md`.
- **Two lanes, shared invariants:** work runs in a **vibe** or a **spec** lane
  (`docs/process/workflow.md`). The memory bank, module boundaries, repo
  language, secret-safety, and commit-on-demand hold in **both** — so switching
  lanes never breaks structure or progress.
- **Comments explain "why", not "what"** — in the repo language only.

### NEVER

- Write a language other than English into the repo.
- Commit secrets (`.env`, keys) or large binaries / build artifacts.
- Hardcode a single external vendor.
- Build a contract-dependent part before its contract exists.
- Break module boundaries.
- Ship behavior-changing code with no test for it.
- Auto-commit without being asked.

## 4. Tech stack

PowerShell runs the project-local setup and its tests. Markdown holds rules, skills, and handoff notes. Graphify provides the code index when available.

## 5. Repo map

- `EFES.md` documents the assistant's setup procedure.
- `scripts/Apply-Efes.ps1` adds missing project files.
- `templates/project/` and `skills/` contain the source files copied during setup.
- `tests/Test-Efes.ps1` covers the starter's file and conflict behavior.

## 6. Commands

- Test the starter with `./tests/Test-Efes.ps1`.
- Apply it from the target assistant using the prompt in `README.md`.

## 7. Tool-specific entry files & commands

- `CLAUDE.md` → points here (Claude Code; ships by default).
- `GEMINI.md` → points here (Gemini CLI; ships by default).
- Codex and Antigravity read this file (`AGENTS.md`) directly.
- Cursor is not wired in this fork; add `.cursor/rules/000-start-here.mdc` on
  demand if it comes into use.

**Slash commands** are optional, **tool-specific** wrappers (Claude Code:
`.claude/commands/`, Cursor: its own format, etc.) that user-trigger a ritual —
e.g. `/wrap`, `/adr`, `/feature` — usually mapping to a skill in `skills/`. They
are **not** pre-generated. The agent **asks the user**, based on the tool
currently in use, whether to create them, and generates only what the user wants.
This stays the user's standing decision — they can ask for (or drop) commands for
any tool at any time later.

## 8. Skills

The canonical skill bundles live under `skills/`. Setup copies them into `.agents/skills/` for Codex and Antigravity and `.claude/skills/` for Claude Code. See [the skill catalog](./skills/README.md).

Use Ponytail for minimal implementation and Caveman for concise chat. Use Grilling for decisions that materially change the next action. Load the relevant Superpowers skill for structured work. If a Superpowers reference uses a plugin namespace, resolve it to the equivalent project-local skill.

## 9. External tools

At the start of every coding task, attempt one query with `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` from the project root before reading source. Use the `.claude/skills` copy if needed. For a known path or exact text, combine the query and a bounded source lookup in one tool call. Verify important references in source. Load the code-map skill for setup or recovery. Use targeted source search if the query is unavailable or unhelpful. If the client denies the query, use targeted search for the rest of that session.

## 10. Agent orchestration

The lead owns the work and uses [Smart Routing](./skills/smart-routing/SKILL.md) before assigning, replacing, or resuming a worker. Verify that the active client can apply a current eligible model and effort. If the settings cannot be verified, keep the work in the lead session. Leave main-chat settings to the user.

The four roles define responsibility and access.

| Role | Agent name | Access | Responsibility |
| --- | --- | --- | --- |
| Explore | `code-explorer` | Read | Targeted repository facts and ownership |
| Fast build | `fast-task-executor` | Read and write | Bounded implementation against established contracts |
| Hard build | `hard-task-specialist` | Read and write | Unresolved design or diagnosis |
| Validate | `validation-runner` | Read | Run checks and report evidence |

Give workers separate ownership and use only as many as the work warrants. The lead integrates the results and owns the handoff. See [routing examples and client checks](./docs/process/model-routing.md).

## 11. Setup gotchas

The setup helper preserves an existing project's files. Do not merge conflicting rules or skill versions without understanding the change. The Git-tracked handoff remains the source for progress and decisions. Treat Graphify as generated project state.
