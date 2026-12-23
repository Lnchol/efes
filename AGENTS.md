# AGENTS.md — Single Source of Truth

> Canonical rules for this repo. Thin wrappers (`CLAUDE.md`, `GEMINI.md`, `README.txt`) point here — edit rules only here.

## 0. Language policy

Use English in this repository; chat with the user may be in any language.

## 1. Project in one sentence

EFES provides a portable project starter for Codex, Antigravity and Claude Code.

## 2. Session protocol

Read at start: (1) `AGENTS.md`, (2) `docs/memory/context.md`, (3) `docs/memory/progress.md`. Load `docs/memory/decisions.md` and `docs/memory/progress-archive.md` only when relevant. Update `docs/memory/progress.md` (and `context.md` / `decisions.md` if changed) at end; full ritual: [ai-session-protocol.md](./docs/process/ai-session-protocol.md).

## 3. Golden rules

- Single source of truth: this file; thin wrappers elsewhere.
- Spec & ADR: start features in `docs/features/<name>.md`; record decisions in `docs/architecture/adr/`.
- Boundaries & quality: vendors behind adapters; no cross-domain imports; shared contracts in one place; "why" comments only. Follow [conventions.md](./docs/process/conventions.md), [definition-of-done.md](./docs/process/definition-of-done.md), [security.md](./docs/process/security.md) ([SECURITY.md](./SECURITY.md)), and [workflow.md](./docs/process/workflow.md).
- Customization token budget: keep client customization metadata (skills, subagents, MCP) at or below 85% of the host token budget (<= 17,000 / 20,000 tokens). Install only project-required skills locally (`efes-code-map`, `smart-routing`), exclude globally provided or unused skills in `docs/efes/manifest.json`, avoid duplicate loose global skills, and retire obsolete plugins (such as Netlify or Graphify). `Start-Session.ps1` runs `Check-SkillBudget.ps1` automatically every 5 commits (run with `-Force` anytime).

### NEVER

- Write non-English into the repo; commit secrets (`.env*`, keys) or binaries/build artifacts.
- Hardcode a single vendor, break module boundaries, or build before contracts exist.
- Ship behavior-changing code without tests, or auto-commit without being asked.

## 4. Tech stack

Use Rust for new implementation, automation and tests wherever feasible. Preserve required browser code, host tooling and existing platform entry points. Do not introduce a Python requirement or run Python unless an explicitly approved Vercel–GitHub connection genuinely requires it. Keep publishing manual unless the owner explicitly requests automation.

PowerShell (7 and 5.1) for setup/tests, Markdown for rules/skills/handoff, optional local efesmap index ([stack.md](./docs/architecture/stack.md)).

## 5. Repo map

- **Entry points:** `EFES.md`, `scripts/Apply-Efes.ps1`, `templates/project/`, `skills/`, `tests/Test-Efes.ps1`, `docs/`.
- **Exclude from routine discovery:** `.efesmap/`, `.agents/skills/`, `.claude/skills/`, `skills/superpowers/` (vendored v7.0.2), `.claude/agents/`, `.codex/`, `tests/fixtures/`, and `.gitignore`d artifacts.
- **Scoped rules:** honor future nested `AGENTS.md` files; treat `templates/project/AGENTS.md` as a starter payload, not local rules.
- Symbols, boundaries, and map maintenance: [docs/architecture/repo-map.md](./docs/architecture/repo-map.md).

## 6. Commands

- `./tests/Test-Efes.ps1 [-Scope All|Core|Bootstrap|Design|Founder|Update|Upgrades|Rules|Safety|EfesMap] [-WithEfesMap]` — starter regression suite (CI runs full `pwsh` + `powershell` per `.github/workflows/ci.yml`; use `-Scope` for focused EFES-repo validation per [efes-dev-policy.md](./docs/process/efes-dev-policy.md)).
- `& ./scripts/Apply-Efes.ps1 -Path <target> -Goal '<goal>'` — apply starter (see `README.md` / `EFES.md`).

## 7. Tool-specific entry files & commands

`CLAUDE.md`, `GEMINI.md`, and `README.txt` point here; Codex and Antigravity read `AGENTS.md` directly; Cursor is on-demand. Optional slash commands (e.g. `.claude/commands/`) are created only when asked.

## 8. Skills

Canonical bundles live in `skills/` (copied to `.agents/skills/` and `.claude/skills/`; [skills/README.md](./skills/README.md)). Use `ponytail` (minimal code), `caveman` (terse chat), `grilling` (consequential decisions), and project-local Superpowers skills (resolve plugin-namespaced references locally).

## 9. External tools

Resume with `& '.agents/skills/smart-routing/Checkpoint.ps1'` when present. At meaningful milestones save a short private next step with `-Action Save -Task <slug> -Next <step> -Files <paths>`. Verify stale state before use. On completion record durable facts in project notes and use `-Action Finish -Task <slug>`. Never save secrets or chats.

On the first prompt each local day, run `& '.agents/skills/efes-code-map/Update-CodeMap.ps1' -Daily` from the project root when available. Use `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` for unfamiliar code. Use the `.claude/skills` copy if needed. Read known paths directly. Verify hits in source and fall back to targeted search on failure or stale results.

## 10. Coordination

The agent handling the user's main command is the Head Ant. It owns the response, decides whether delegation helps, and chooses how to coordinate the work. Respect the user's model settings and host permissions. No mandatory worker, role sequence or dispatch command.

See [Smart Routing](./skills/smart-routing/SKILL.md) for skill selection, design, video and browser QA.

## 11. Setup gotchas

`scripts/Apply-Efes.ps1` preserves existing files; inspect conflicts before merging rules or skills. Git-tracked `docs/memory/` is handoff truth; `.efesmap/` is generated local state.
