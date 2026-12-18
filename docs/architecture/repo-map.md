# Repository map

Lightweight orientation map for this Efes checkout. Detailed companion to `AGENTS.md` §5.

## Entry points and ownership

| Path | Role | Key symbols / files |
| --- | --- | --- |
| `AGENTS.md` | Canonical repository rules (`§0`–`§11`) | Thin pointers: `CLAUDE.md`, `GEMINI.md`, `README.txt` |
| `EFES.md` | Assistant setup procedure | User guides: `README.md`, `HOW-TO-USE.md` |
| `scripts/Apply-Efes.ps1` | Non-destructive starter installer & self-update entry point | `Set-ProjectInstructions`, `Add-ProjectSkill`, `Update-EfesSkill`, `Initialize-Graphify`, `Initialize-CodeMap`; update engine in `scripts/EfesUpdate.ps1`; release metadata in `efes-release.json` |
| `skills/efes-code-map/` | Local Graphify wrapper and helpers | `Query-CodeMap.ps1`, `Update-CodeMap.ps1`, `GraphifyCli.ps1` (`Get-EfesPackageManager`, `Get-EfesGraphify`, `Get-EfesMapFiles`, `Invoke-EfesGraphify`, `Get-EfesIndexSnapshot`, `Compare-EfesIndexSnapshots`, `Repair-EfesInterruptedMapSwap`) |
| `skills/` | Canonical Efes-owned skill sources | `skills/README.md`, `skills/smart-routing/SKILL.md`, `skills/smart-routing/office-routes.json`, `skills/smart-routing/design-routes.json`, `skills/smart-routing/founder-routes.json`, `skills/design-chief/SKILL.md`, `skills/founder/SKILL.md`, `skills/efficient-codebase-navigation/SKILL.md`, `skills/wrap-session/SKILL.md` |
| `templates/project/` | Starter payloads copied to target repos | `templates/project/AGENTS.md`, `templates/project/CLAUDE.md` |
| `tests/Test-Efes.ps1` | Starter regression suite | CI matrix: `.github/workflows/ci.yml` (`pwsh` + `powershell`) |
| `tools/evren-worker/` | Disabled EVREN worker prototype for the EFES checkout | Rust quota and approval policy, text adapter, and mocked transport tests |
| `benchmarks/token-cost/` | Paired context benchmark and independent fixture graders | `Run-Benchmark.ps1`, `manifest.json`, `tests/Test-TokenBenchmark.ps1` |
| `docs/memory/` | Living session handoff and project intent | `context.md`, `progress.md`, `progress-archive.md`, `decisions.md`, `project.json` |
| `docs/process/` | Workflow, conventions, security, routing | `ai-session-protocol.md`, `workflow.md`, `conventions.md`, `definition-of-done.md`, `security.md`, `model-routing.md`, `efes-dev-policy.md` |
| `docs/features/` | Feature specs and measurements | `universal-project-starter.md`, `startup-context.md`, `context-handoff.md`, `efficient-codebase-navigation.md`, `graphify-first.md`, `incremental-indexing.md`, `self-update.md`, `design-chief.md`, `founder-skill.md`, `ants-collaboration.md` |
| `docs/architecture/adr/` | Architecture Decision Records | Numbered `0001`–`0020` + `_template.md` |
| `SECURITY.md` | Security reporting entry point | Full policy in `docs/process/security.md` |

## Module boundaries and single sources of truth

- **Rules:** Edit repository rules only in root `AGENTS.md`. Keep `CLAUDE.md`, `GEMINI.md`, and `README.txt` as pure pointers.
- **Starter templates vs repo rules:** `templates/project/AGENTS.md` is a downstream starter payload hash-coupled to `scripts/Apply-Efes.ps1` and `tests/Test-Efes.ps1` — do not treat it as scoped rules for editing `templates/`, and update its SHA-256 hashes/fixtures if it changes.
- **Skills:** Edit Efes skills only under `skills/<name>/`. Never edit generated mirror copies under `.agents/skills/` or `.claude/skills/`. Keep vendored `skills/superpowers/` (v7.0.2) unchanged.
- **Session state:** Keep living state in `docs/memory/`, not in `AGENTS.md` or this map.

## Routine-discovery exclusions

Skip these paths during routine repository searches unless the task explicitly targets them:

- **Generated / local outputs:** `graphify-out/`, `docs/memory/checkpoints/`, `.agents/skills/`, `.claude/skills/` (including legacy git-tracked mirror files), `**/*.local.json`
- **Vendored upstream:** `skills/superpowers/`
- **Tool-specific agent definitions (do not edit unless explicitly requested):** `.claude/agents/`, `.codex/`
- **Fixtures and ignored artifacts:** `tests/fixtures/`, plus `.gitignore`d secrets and build/vendor outputs (`.env*`, `*.pem`, `*.key`, `node_modules/`, `vendor/`, `.venv/`, `dist/`, `build/`, `out/`, `target/`)

Exclusions align with `.gitignore` and `.graphifyignore`.

## Directory-specific instructions

No nested repository-scoped `AGENTS.md` files currently exist. Honor any scoped `AGENTS.md` added later, while keeping `templates/project/AGENTS.md` recognized as a template payload.

## Keeping this map current

- Update this file only for structural changes: adding, moving, or renaming top-level directories, entry scripts, templates, or discovery exclusions. Never add session notes or volatile status here.
- Verify listed paths during `wrap-session` or review with `git ls-files` and `Test-Path -LiteralPath`.
