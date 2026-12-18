# AGENTS.md — Single Source of Truth

> Canonical rules for this repo. Thin wrappers (`CLAUDE.md`, `GEMINI.md`, `README.txt`) point here — edit rules only here.

## 0. Language policy

Use English in this repository; chat with the user may be in any language.

## 1. Project in one sentence

Efes uses Head Ants and Ants via Smart Routing as its main task solver for Codex, Antigravity, and Claude Code, shipping as a project starter.

## 2. Session protocol

Read at start: (1) `AGENTS.md`, (2) `docs/memory/context.md`, (3) `docs/memory/progress.md`. Load `docs/memory/decisions.md` and `docs/memory/progress-archive.md` only when relevant. Update `docs/memory/progress.md` (and `context.md` / `decisions.md` if changed) at end; full ritual: [ai-session-protocol.md](./docs/process/ai-session-protocol.md).

## 3. Golden rules

- Single source of truth: this file; thin wrappers elsewhere.
- Spec & ADR: start features in `docs/features/<name>.md`; record decisions in `docs/architecture/adr/`.
- Boundaries & quality: vendors behind adapters; no cross-domain imports; shared contracts in one place; "why" comments only. Follow [conventions.md](./docs/process/conventions.md), [definition-of-done.md](./docs/process/definition-of-done.md), [security.md](./docs/process/security.md) ([SECURITY.md](./SECURITY.md)), and [workflow.md](./docs/process/workflow.md).

### NEVER

- Write non-English into the repo; commit secrets (`.env*`, keys) or binaries/build artifacts.
- Hardcode a single vendor, break module boundaries, or build before contracts exist.
- Ship behavior-changing code without tests, or auto-commit without being asked.

## 4. Tech stack

Use Rust for new implementation, automation and tests wherever feasible. Preserve required browser code, host tooling and existing platform entry points. Do not introduce a Python requirement or run Python unless an explicitly approved Vercel–GitHub connection genuinely requires it. Keep publishing manual unless the owner explicitly requests automation.

PowerShell (7 and 5.1) for setup/tests, Markdown for rules/skills/handoff, optional local Graphify index ([stack.md](./docs/architecture/stack.md)).

## 5. Repo map

- **Entry points:** `EFES.md`, `scripts/Apply-Efes.ps1`, `templates/project/`, `skills/`, `tests/Test-Efes.ps1`, `docs/`.
- **Exclude from routine discovery:** `graphify-out/`, `.agents/skills/`, `.claude/skills/`, `skills/superpowers/` (vendored v7.0.2), `.claude/agents/`, `.codex/`, `tests/fixtures/`, and `.gitignore`d artifacts.
- **Scoped rules:** honor future nested `AGENTS.md` files; treat `templates/project/AGENTS.md` as a starter payload, not local rules.
- Symbols, boundaries, and map maintenance: [docs/architecture/repo-map.md](./docs/architecture/repo-map.md).

## 6. Commands

- `./tests/Test-Efes.ps1 [-Scope All|Core|Bootstrap|Design|Founder|Update|Upgrades|Rules|Safety|Graphify] [-WithGraphify]` — starter regression suite (CI runs full `pwsh` + `powershell` per `.github/workflows/ci.yml`; use `-Scope` for focused EFES-repo validation per [efes-dev-policy.md](./docs/process/efes-dev-policy.md)).
- `& ./scripts/Apply-Efes.ps1 -Path <target> -Goal '<goal>'` — apply starter (see `README.md` / `EFES.md`).

## 7. Tool-specific entry files & commands

`CLAUDE.md`, `GEMINI.md`, and `README.txt` point here; Codex and Antigravity read `AGENTS.md` directly; Cursor is on-demand. Optional slash commands (e.g. `.claude/commands/`) are created only when asked.

## 8. Skills

Canonical bundles live in `skills/` (copied to `.agents/skills/` and `.claude/skills/`; [skills/README.md](./skills/README.md)). Use `ponytail` (minimal code), `caveman` (terse chat), `grilling` (consequential decisions), and project-local Superpowers skills (resolve plugin-namespaced references locally).

## 9. External tools

In this EFES repo, orient Markdown, doc, and known-path tasks from [repo-map.md](./docs/architecture/repo-map.md) with native read/search tools instead of spawning `Query-CodeMap.ps1`. For unfamiliar code-symbol discovery when `graphify-out/` is present, attempt one query: `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` (or `.claude/skills` copy), verify in source, and fall back to targeted source search for the rest of the session if unavailable, stale, unhelpful, or denied.

## 10. Agent orchestration

Start every project command, including quick reads, with Smart Office Intake via the [Smart Routing source](./skills/smart-routing/SKILL.md). This source governs if installed copies differ. Keep Head Ants on the owner's exact model with at most 2 active Ants. [ADR-0023](./docs/architecture/adr/0023-smart-office.md) replaces the stock universal high floor and small-task inline exemption. Verify worker settings, preserve high+ document safeguards and defer unsupported reading. Assembly, QA and Desk Ops are conditional stages. The roles below define access only.

| Role | Agent name | Access | Responsibility |
| --- | --- | --- | --- |
| Explore | `code-explorer` | Read | Targeted repository facts and ownership |
| Fast build | `fast-task-executor` | Read and write | Bounded implementation against established contracts |
| Hard build | `hard-task-specialist` | Read and write | Unresolved design or diagnosis |
| Validate | `validation-runner` | Read | Run checks and report evidence |

Give workers separate ownership; the lead integrates results and owns handoff ([model-routing.md](./docs/process/model-routing.md)). Use [Smart Routing](./skills/smart-routing/SKILL.md) for material UI changes, standalone design review, programmatic video, and browser QA.

## 11. Setup gotchas

`scripts/Apply-Efes.ps1` preserves existing files; inspect conflicts before merging rules or skills. Git-tracked `docs/memory/` is handoff truth; `graphify-out/` is generated local state.
