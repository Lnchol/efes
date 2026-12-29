# Feature: One-phrase install

> Spec before code. Fill this out before implementing.

## Status

Done <!-- Draft | Approved | In progress | Done -->

## Problem

Setting up EFES in a new or existing project previously required users to remember starter paths, copy a multi-line prompt from `EFES.md`, and manually interpret raw component IDs when conflicts appeared. Agents lacked a lightweight, globally discoverable meta-skill and a consistent conflict-resolution contract (`ConflictDetails` and `-ResolveConflicts`) to guide users safely through setup in a single natural-language request.

## Scope

**In scope:**

- Global meta-skill `skills/efes-install/SKILL.md` with compact YAML frontmatter (< 500 chars) triggering on short phrases such as `"implement efes"`, `"implement efes into my current project"`, and `"implement efes and begin new project"`.
- Cross-shell installer `scripts/Install-EfesGlobal.ps1` (PowerShell 7 and Windows PowerShell 5.1, pure .NET, no external dependencies) installing `efes-install` to `~/.agents/skills/efes-install` and `~/.claude/skills/efes-install` and writing `%LOCALAPPDATA%/EFES/config.json`.
- Clean `-DryRun` and `-Uninstall` support that preserves sibling skills and rejects reparse points.
- Documentation updates in `README.md`, `EFES.md`, `HOW-TO-USE.md`, and `skills/README.md` reflecting the one-phrase workflow, `ConflictDetails`, `-ResolveConflicts Preserve|Merge|Overwrite`, and automatic `.gitignore` merging.
- Automated regression test `tests/Test-EfesGlobalInstall.ps1`.

**Out of scope:**

- Adding `efes-install` to `$coreSkillNames` in `scripts/Apply-Efes.ps1` (downstream projects must not receive a duplicate project-local copy).
- Copying `efes-install` into `~/.gemini/config/skills/` (skipped intentionally to avoid duplicate skill discovery warnings in `Check-SkillBudget.ps1`).
- Changing the pinned Windows Codex bootstrap workflow (`docs/features/project-bootstrap.md`).
- Automatic Git commits, pushes, or publishing.

## Input contract (if applicable)

### `scripts/Install-EfesGlobal.ps1`

Parameters:
- `-StarterPath <string>`: defaults to `Split-Path -Parent $PSScriptRoot`. Must contain `skills/efes-install/SKILL.md` during install.
- `-Targets <string[]>`: `ValidateSet('Agents', 'Claude')`, default `@('Agents', 'Claude')`.
- `-HomeOverride <string>`: optional test/isolation override for `[Environment]::GetFolderPath('UserProfile')`.
- `-ConfigRootOverride <string>`: optional test/isolation override for `[Environment]::GetFolderPath('LocalApplicationData')`.
- `-DryRun <switch>`: previews changes without writing or deleting files.
- `-Uninstall <switch>`: removes installed `efes-install` target folders and `EFES/config.json` (plus empty `EFES` folder) without touching sibling skills.

Global config (`%LOCALAPPDATA%/EFES/config.json`, UTF-8 without BOM):

```json
{
  "schemaVersion": 1,
  "starterPath": "<full path>"
}
```

Return object:

- `Status`: `'planned'` (`-DryRun`) or `'ok'`
- `StarterPath`: resolved full path string
- `InstalledTargets`: `[string[]]` of target directories (empty after `-Uninstall`)
- `ConfigPath`: full path to `EFES/config.json`
- `Action`: `'install'`, `'uninstall'`, or `'unchanged'`

### Downstream `scripts/Apply-Efes.ps1` conflict contract

- `-ResolveConflicts`: optional `ValidateSet('Preserve', 'Merge', 'Overwrite')`, default `'Preserve'`.
  - `Preserve`: retains conservative default and reports all conflicts.
  - `Merge`: appends/updates `<!-- EFES:START -->` ... `<!-- EFES:END -->` in custom `AGENTS.md`, adopts `@AGENTS.md` in custom `CLAUDE.md` (recognizing `@AGENTS.md` and `@./AGENTS.md`), and adopts `Read and follow [AGENTS.md](./AGENTS.md).` in existing `GEMINI.md` (only touched if present) without altering user text; auto-merges missing `.gitignore` entries under `# EFES` (`/docs/memory/checkpoints/`, `/.efesmap/`, `/.efes-update-*/`); preserves locally modified skills and `docs/memory/*`.
  - `Overwrite`: transactionally replaces conflicting managed rules (`AGENTS.md`, `CLAUDE.md`) and managed skills (backed up via `Save-EfesRecovery` for `Restore-Efes.ps1`), adopts pointer in existing `GEMINI.md` without deleting user text, and never overwrites `docs/memory/context.md`, `progress.md`, `decisions.md`, or `project.json`.
- `-AdoptRules`: `ValidateSet('AGENTS.md', 'CLAUDE.md', 'GEMINI.md')` (backward-compatible).
- `ConflictDetails`: array of structured objects returned alongside the backward-compatible `Conflicts` string array on all return objects (`Check`, `Plan`/`DryRun`, `Apply`, `incompatible`, `error`). Each item exposes: `Id`, `Path`, `Kind`, `Reason`, `RecommendedAction`, and `ResolvableWith` (`Merge`, `Overwrite`, `Preserve`, `ExcludeComponents`, `Manual`).
- `Kind` values: `existing_custom_rules`, `locally_modified_skill`, `unknown_skill`, `obsolete_component`, `tracked_deletion`, `invalid_json`, `incompatible_path`, `excluded_present`, `missing_dependency`.

## Flow

1. **Once per machine**: Clone `https://github.com/Lnchol/efes.git` to `$HOME/efes-starter` and run `./scripts/Install-EfesGlobal.ps1`. Wait for `Status = ok` and verify `config.json` points to the starter checkout.
2. **Detect mode**: On `"implement efes..."`, the agent checks whether the active workspace is an existing project or an empty/new folder. For current projects it inspects Git status, rule/memory files, and infers a draft 1-sentence goal. For new projects in a non-empty workspace it asks one concise question for folder path/name and goal.
3. **Locate starter**: Check `%LOCALAPPDATA%/EFES/config.json` (`starterPath`), `$env:EFES_HOME`, `$HOME/efes-starter`, then the current repo if it contains `scripts/Apply-Efes.ps1`. Ask before cloning if none is found.
4. **Dry-run preview**: Run `Apply-Efes.ps1 -Path $project -Goal $goal -DryRun` and inspect `Status`, `UpdatePlan.Items`, `Conflicts`, and `ConflictDetails`.
5. **Guided conflict resolution**: If `ConflictDetails` is empty, apply immediately. Otherwise show `Path`, `Kind`, `Reason`, and `RecommendedAction`, let the user choose `Merge`, `Preserve`, `Overwrite` (with automatic backup, never touching `docs/memory/*`), or `-ExcludeComponents`, and wait before applying.
6. **Apply, verify, and kickoff**: Apply the chosen options, verify `Status -eq 'ok'` and `docs/efes/manifest.json`, report `$result.Transaction.Backup` and exact `Restore-Efes.ps1` undo command, optionally offer `Install-EfesMap.ps1` when `cargo` is available, run `Start-Session.ps1` smoke check if present, and close with the mode-appropriate summary.

**Edge cases and failure modes:**

- Reparse points on any managed target path, ancestor (`~/.agents`, `~/.agents/skills`, `~/.claude`, `~/.claude/skills`, `EFES`), config file, or source skill file abort with an error before writing or deleting.
- Missing `skills/efes-install/SKILL.md` during install throws immediately without modifying global folders or `config.json`.
- Repeat installs and repeat uninstalls are idempotent (`Action = 'unchanged'`).
- Stale extra files inside an existing target `efes-install/` folder are cleaned up on reinstall without touching sibling skill directories.
- Zero-install users without `Install-EfesGlobal.ps1` can paste the one-liner referencing `https://github.com/Lnchol/efes` directly into any agent session.

## Acceptance criteria

- [x] `skills/efes-install/SKILL.md` exists with YAML frontmatter strictly under 500 characters and is not added to `$coreSkillNames`.
- [x] `scripts/Install-EfesGlobal.ps1` runs on both `pwsh` 7 and `powershell.exe` 5.1 with no PS 7-only syntax and no external dependencies.
- [x] Default targets are `~/.agents/skills/efes-install` and `~/.claude/skills/efes-install` only (never `~/.gemini/config/skills/`).
- [x] `config.json` is written as UTF-8 without BOM with `schemaVersion: 1` and resolved `starterPath`.
- [x] `-DryRun`, idempotent repeat install, reparse-point rejection, and `-Uninstall` (preserving sibling skills) pass in `tests/Test-EfesGlobalInstall.ps1`.
- [x] `README.md`, `EFES.md`, `HOW-TO-USE.md`, and `skills/README.md` document the one-phrase workflow, `ConflictDetails`, `-ResolveConflicts`, `.gitignore` merge, and `Install-EfesGlobal.ps1`.
