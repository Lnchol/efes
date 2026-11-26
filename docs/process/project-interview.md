# Optional project interview

Use these prompts when a choice affects the next action. Ask one useful question, give a recommendation, and keep moving as soon as the goal is clear. The prompts retain the original governance options for projects that need them.


### A. Identity

- **Product name** and **codename/folder**.
- **One-sentence pitch** (what it is, in a single line).
- **Current status** (what stage the project is at right now).
- **License + copyright holder** (default: this fork's own proprietary
  license/owner — offer to keep it or pick a different license for this
  project, e.g. MIT if it's meant to be shared). The skeleton ships
  `LICENSE` pre-filled for its own owner — a new project forked from it
  should confirm whether to keep that or rewrite it (it carries no
  `{{...}}`, so the placeholder guard won't catch it — rewrite it by hand
  if it changes).

### B. Product (vision)

- **Problem** it solves (the #1 pain).
- **Solution** approach (the core mechanism / unfair advantage).
- **Target users** (who, technical level).
- **Differentiation** (why this over alternatives).
- **MVP scope** vs **out-of-scope (for now)**.

### C. Tech stack

Walk only the layers the project actually needs. For each, ask the user's
preference; if they have none, propose options suited to their ecosystem and let
them pick. Possible layers (not a checklist to force):

- **Project type & repo shape** — single package or multi-package workspace? Which
  workspace/build tooling fits the chosen ecosystem?
- **Language(s) / runtime(s).**
- **Frontend / UI** (if any) — framework, styling.
- **Backend / services** (if any) — framework.
- **Data layer** — database/store + how migrations are managed (if any).
- **Background work** — queue / scheduler / jobs (if any long-running work).
- **Realtime / messaging** (if needed).
- **Auth / identity** (if needed).
- **Billing / payments** (if needed).
- **Storage** — files/assets/blobs (if needed).
- **Heavy/external compute or third-party APIs** — a separate runtime "world"?
- Pin **versions** where it matters (record in `stack.md`).
- **Choose modern, non-deprecated tooling defaults — don't carry legacy ones.**
  When pinning a compiler/runtime config, avoid options already deprecated and
  slated for removal. _Example (TypeScript):_ don't use `moduleResolution: "node"`/
  `"node10"` or `baseUrl` — both are removed in TS 7.0. Use `moduleResolution:
  "bundler"` (bundled libs/apps) or `"nodenext"` (Node services), and express
  path aliases via `paths` (relative, no `baseUrl`). Carrying a legacy default
  into a fresh project just schedules a forced migration later.

> For every layer that depends on an **external vendor**, default to **provider
> independence**: put it behind an interface/adapter so it can be swapped. Confirm
> with the user which dependencies are pluggable vs. deliberately fixed.

### D. Architecture constraints

- **Separate worlds / boundaries?** Are there parts in a different language,
  runtime, repo, or image with a hard boundary between them? Define it.
- **Sync vs async** — should long operations be **job-based + event-driven**
  (queue + push) rather than blocking? (Recommended whenever long work exists.)
- **Module boundaries** — should domains avoid importing each other directly, with
  shared contracts living in one place? (Recommended for anything non-trivial.)
- **Single-source-of-truth rules** — is there a piece of state that must be the
  one authority for something? Name it.
- **Contract-first rules** — is there anything that must not be built before its
  contract/schema/spec exists? Name it.
- **Performance expectations** — are there latency/throughput targets or budgets
  worth stating up front (e.g. an endpoint's p95, a job's runtime)? Stack-specific
  and optional, but ask early; record any that the user names. (UI projects also
  get a perf budget in the design system — §E.)

### E. Design (only if there is a UI)

- Brand feel / tone (let the user describe it).
- Need a **design system** (tokens + components + performance budget)?
- Marketing/landing surface? Rendering mode.
- Accessibility + motion expectations.

### F. Process & tooling

- **Repo language policy** — which single language is written into the repo?
  (Conversation can be any language; the repo is one.)
- **Which agents/tools** will read the repo — **Claude Code, Codex CLI, and
  Gemini CLI ship by default in this fork** (`CLAUDE.md`, `AGENTS.md` read
  natively by Codex, `GEMINI.md`); Cursor/Copilot/others are added on demand
  only if actually in use.
- **Default lane** — the workflow has a **vibe** and a **spec** lane sharing the
  same invariants (`docs/process/workflow.md`). Default to **vibe** while
  solo/pre-alpha; confirm when the spec lane + PR review takes over (alpha/beta).
- **Skills** — the built-in general skills (`wrap-session`, `write-adr`,
  `review-own-diff`, `clean-code`, `write-tests`, `ponytail`, `caveman`) ship
  already; `ponytail` (minimal code) and `caveman` (terse chat output) are
  always-on baselines ([ADR-0004](docs/architecture/adr/0004-vendor-ponytail-caveman-skills.md)).
  Ask whether to **research and add project-type skills** (from skill
  registries / the web) for the chosen stack, into `skills/`.
- **Skill wiring (per tool in use)** — `skills/` stays the single source, but
  each agent tool discovers skills natively so descriptions load lazily
  (progressive disclosure) instead of relying on the agent reading `AGENTS.md`
  §8 voluntarily. Claude Code (`.claude/skills/` symlinks) ships pre-wired in
  the skeleton — keep in sync when skills are added/removed. Other tools —
  their native skill/rule location, pointing at `skills/`, generated on
  demand for tools actually in use.
- **Agent roster (already vendored)** — this fork ships a fixed 4-role
  delegation roster (`code-explorer` → `fast-task-executor` /
  `hard-task-specialist` → `validation-runner`) in both `.claude/agents/`
  and `.codex/agents/`, with the top-level session itself acting as general
  manager (no 5th orchestrator agent — see `AGENTS.md` §10). The interview
  does **not** decide whether to create these; it gathers what's needed to
  **specialize** them for this project: key paths/entry points, the actual
  test/validation commands (`validation-runner`'s job), and concrete
  examples of bounded versus genuinely deep work. Ask which verified models
  and efforts are available in each tool, any explicit worker overrides, and
  which settings the user wants for the main chat. Do not recommend the most
  capable manager by default or pin main-chat settings without their request.
  Efes's personal Codex worker profile permits only `gpt-6.1-sol` and
  `gpt-6-astra`; record verified availability and supported efforts. Other
  tools need a confirmed standard/deep mapping, not invented equivalent models.
  Explain that the lead assesses each task and selects settings at dispatch;
  roles provide responsibility/access without model or effort pins. Keep
  trivial/coupled work in the main chat and normally cap useful parallel work
  at three workers. Explicit worker settings win when supported; tool controls
  that cannot apply them must be reported rather than silently inherited.
- **Slash commands** — optional, **tool-specific** wrappers (`/wrap`,
  `/adr`, `/feature`, lane-switch), one set per agent in use, mapping to the
  `skills/`. **Do not pre-generate them.** Based on the tool the user is
  currently working in, **ask** whether to create command files; generate only
  what they want, in that tool's format. This stays the user's standing decision
  — offer it again later, on demand.
- **MCP / external tools** to wire (if any) → fill `AGENTS.md` §9. Worth
  suggesting: a code-navigation MCP (e.g. **Serena** — LSP-based, symbol-level
  reads instead of whole files; token-efficient once real code exists — wire it
  post-scaffold and re-index as the code grows).
- **Commit convention** (e.g. Conventional Commits) + branch naming.
- **Commit-on-demand** rule (recommended: never commit unless asked).
- **Testing for behavior changes.** Which **test runner** fits the chosen
  stack (Vitest/Jest, pytest, `go test`, …)? Confirm the levels that apply
  (unit / integration / e2e), a coverage floor, and that **test-first** holds in
  the spec lane. Once a runner is selected, record
  the command in `AGENTS.md` §6 and `.github/workflows/ci.yml`.
- **Quality gates** for Definition of Done (lint, typecheck, tests, format — as
  applicable). Fill the CI commands in `.github/workflows/ci.yml` once known.
  Offer local pre-commit hooks in the stack's idiom (e.g. husky + lint-staged +
  commitlint for JS/TS, `pre-commit` for Python) — fast checks locally, slow
  ones in CI (`docs/process/automation.md`).
- **Non-obvious patterns** — capture any known footguns/gotchas into `AGENTS.md`
  §11 (highest-signal section); keep adding to it as they're discovered.
- **Task tracking** — start with an in-repo markdown roadmap, move to issues later?

### G. Roadmap

- Break the work into **phases** (Phase 0 = governance, Phase 1 = scaffold, then
  feature phases). Confirm the phase ordering and what "done" means per phase.
