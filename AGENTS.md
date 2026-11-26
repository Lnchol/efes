# AGENTS.md — Single Source of Truth

> This is the **canonical** rules file for this repository. Every other agent
> entry file (`CLAUDE.md`, `.cursor/rules/*`, etc.) is a thin pointer to this
> one. **If a rule changes, change it here** — others reference it, never
> duplicate.

## 0. Language policy

Use English in this repository. Conversation with the user may be in any language.

## 1. Project in one sentence

Efes is a prompt-driven project starter for Codex, Antigravity, and Claude Code.

## 2. Session protocol

**At the start of every session**, read in this order:

1. This file (`AGENTS.md`)
2. `docs/memory/context.md` — current working state
3. `docs/memory/progress.md` — done / in progress / next
4. `docs/memory/decisions.md` — the "why" log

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

Graphify builds the local code map. See skills/efes-code-map/SKILL.md for the pending, refresh, and query workflow.

## 10. Agent orchestration

The top-level session is the general manager. It analyzes the user's request
before selecting workers; there is no separate orchestrator agent and no
recommendation to use the strongest model for every session. Main-chat model
and effort remain the user's choice. Explicit worker model/effort instructions
take precedence over automatic recommendations.

The four roles define responsibility and access, not model or effort:

| Role | Agent name in both tools | Access | Responsibility |
| --- | --- | --- | --- |
| Explore | `code-explorer` | read-only | targeted repository facts and ownership |
| Fast build | `fast-task-executor` | read-write | bounded implementation against established contracts |
| Hard build | `hard-task-specialist` | read-write | deep reasoning, unresolved design or diagnosis |
| Validate | `validation-runner` | read-only | run checks and report evidence; never fix code |

### Assess, select, then dispatch

1. Identify intent, deliverable, constraints, explicit overrides and authorization.
   Read enough of the affected contract to assess the actual scoped operation.
2. Assess complexity, uncertainty, consequences of a mistake, and useful
   independent responsibilities. Prompt length, file count, a role name and
   background domain words are not difficulty measures. Record real risks;
   do not invent architecture/geometry risks for ordinary research or hide
   safety/security/data-loss risks to lower effort.
3. Select a verified available model and supported effort together. Efes's
   personal Codex profile uses only `gpt-6.1-sol` and `gpt-6-astra`; other tools
   get a confirmed standard/deep model mapping during the interview. Never
   assume availability, context capacity, effort support or equivalent tiers
   across providers. If no eligible pair exists, keep work in the main chat
   and state the limitation. Do not dispatch an unavailable or older Codex model.

| Actual scoped work | Codex model | Automatic effort |
| --- | --- | --- |
| Risk-free text, formatting, mechanical edit | 6.1 Sol | low |
| Bounded implementation, research, ordinary plan/review | 6.1 Sol | medium |
| Complex work, substantial uncertainty or consequential behavior | 6.1 Sol | high |
| Deep architecture, geometry interpretation, unknown-cause diagnosis | Astra | high |
| Complex/deep work with high uncertainty and high consequence | Sol/Astra by scope | xhigh |

Automatic selection never chooses max/ultra. Explicit user worker effort wins
and must be supported exactly; inherited main-chat effort is not an explicit
worker instruction. Automatic effort can rise to the nearest supported level
through xhigh. Deep work can fall back to eligible Sol if Astra is unavailable;
record the fallback. Missing required context capacity or effort support cannot
authorize dispatch. Verify actual tool controls before claiming a setting was
applied; if controls are absent, state the limitation and use the main chat.

Keep trivial or tightly coupled work in the main chat. Use one worker for a
substantial isolated responsibility, or normally at most three parallel workers
for independent work with separate ownership. Independent review is useful for
consequential changes; a mandatory explore/build/validate relay for every small
task wastes context. Do not duplicate a running investigation or create repeated
planning/review cycles without new evidence. More workers or higher effort do
not establish better results or lower cost.

Before dispatch, name the worker's files/responsibility, evidence and acceptance
check, then explicitly pass the selected model and effort where supported. Role
templates have no fixed model or effort settings. If a native role conflicts,
use a generic worker with the role instructions and selected settings; do not
silently inherit a different model. Workers preserve other edits and follow §3.
The lead integrates results and owns the memory-bank update. When new evidence
changes difficulty, stop the worker, record why, reroute remaining work and
dispatch a replacement with a concise handoff. If workers are unavailable,
continue useful authorized work in the main chat and report that limit.

Detailed assessment examples and tool limitations are in
`docs/process/model-routing.md`. The bootstrap fills the existing four roles'
project orientation without reintroducing model/effort pins. This is an
orchestrator protocol, not a hook that changes the active chat or intercepts
dispatch; no routing accuracy or cost savings has been measured.

## 11. Setup gotchas

The setup helper preserves an existing project's files. Do not merge conflicting rules or skill versions without understanding the change. The Git-tracked handoff remains the source for progress and decisions. Treat Graphify as generated project state.
