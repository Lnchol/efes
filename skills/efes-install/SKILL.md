---
name: efes-install
description: Set up EFES in a current or new project. Trigger on "implement efes", "implement efes into my current project", "implement efes and begin new project", "install efes", "setup efes", or "add efes to this project".
---

# Install EFES

Set up EFES in either an existing project or a brand-new folder using the shared PowerShell installer (`scripts/Apply-Efes.ps1`). Never commit, push, or publish unless the user explicitly asks.

## Step 1 — Detect mode (current vs new project)

1. Check the active workspace root and whether it is empty.
2. **Current project** (default when the workspace is non-empty and the user did not ask for a new project):
   - Confirm the active workspace root is the intended project directory.
   - Inspect Git status (if it is a Git repository) and check existing rule/memory files: `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.gitignore`, and `docs/memory/`.
   - Infer a draft 1-sentence project goal from existing docs or manifests (such as `README.md`, `package.json`, `Cargo.toml`, `pyproject.toml`, or `docs/memory/context.md`). Ask at most 1 focused question if the goal is still unclear.
3. **New project** (empty workspace, or the user explicitly asked to start a new project):
   - If the workspace is empty, use it directly.
   - If the workspace is non-empty and the user asked for a new project, ask 1 concise question for the new folder path/name and 1-sentence goal (omit whichever the user already gave).
   - Create the target directory (and offer or run `git init` if appropriate for the user's request).

## Step 2 — Locate the EFES starter

Check these locations in order and use the first directory that contains `scripts/Apply-Efes.ps1`:

1. `%LOCALAPPDATA%/EFES/config.json` -> `starterPath`
2. `$env:EFES_HOME`
3. `$HOME/efes-starter`
4. The current workspace itself if it contains `scripts/Apply-Efes.ps1` (do not install the starter into itself unless explicitly requested; use a separate target folder).

If none is found, ask for brief confirmation before cloning `https://github.com/Lnchol/efes.git` into `$HOME/efes-starter` (or the user's preferred path).

Verify the starter and target resolve to separate directories before proceeding.

## Step 3 — Dry-run preview

Run the installer in preview mode using literal values for `$project` and `$goal`:

```powershell
$setup = Join-Path $efes 'scripts/Apply-Efes.ps1'
$preview = & $setup -Path $project -Goal $goal -DryRun
$preview.FilePlan | Format-Table Path, Action, Before, After
$preview | Format-List Status, Error, Conflicts
$preview.UpdatePlan.Items | Format-Table Id, State, Action
$preview.ConflictDetails | Format-Table Path, Kind, Reason, RecommendedAction
```

Stop and report if `Status` is `error` or the plan is incompatible.

## Step 4 — Guided conflict resolution

- If `$preview.ConflictDetails` is empty (and `$preview.Conflicts` is empty), proceed directly to Step 5.
- Otherwise, present a concise table or list from `ConflictDetails` showing `Path`, `Kind`, `Reason`, and `RecommendedAction`, and offer these options:
  1. **Merge** (`-ResolveConflicts Merge`, recommended for existing projects with custom rules) — preserves custom rules, appends or updates the `<!-- EFES:START -->` ... `<!-- EFES:END -->` block in `AGENTS.md`, adds `@AGENTS.md` to `CLAUDE.md` and `Read and follow [AGENTS.md](./AGENTS.md).` to an existing `GEMINI.md` without altering user text, auto-merges missing `.gitignore` entries under `# EFES`, and keeps locally modified skills and `docs/memory/*` safe.
  2. **Preserve** (`-ResolveConflicts Preserve`) — installs compatible files and leaves all conflicting paths untouched.
  3. **Overwrite with backup** (`-ResolveConflicts Overwrite`) — replaces conflicting managed rules (`AGENTS.md`, `CLAUDE.md`) and managed skills with an automatic recovery backup so `Restore-Efes.ps1` can revert cleanly, and adopts the pointer in an existing `GEMINI.md` without deleting user text. Never overwrites `docs/memory/context.md`, `progress.md`, `decisions.md`, or `project.json`.
  4. **Exclude components** — pass `-ExcludeComponents <id,...>` to skip specific skills or components.

Wait for the user's choice before running apply when conflicts exist.

## Step 5 — Apply, verify, and kickoff

1. Run `Apply-Efes.ps1` with the chosen options:

   ```powershell
   if (!$mode) { $mode = 'Preserve' }
   $choices = @{ Path = $project; Goal = $goal; ResolveConflicts = $mode }
   $final = & $setup @choices -DryRun
   if ($final.Status -ne 'planned' -or !$final.PlanHash) { throw 'Review the failed preview.' }
   $final.FilePlan | Format-Table Path, Action, Before, After
   $result = & $setup @choices -ExpectedPlan $final.PlanHash
   $result | Format-List Status, Readiness, Error, Conflicts
   Test-Path -LiteralPath (Join-Path $project 'docs/efes/manifest.json')
   ```

   Include chosen exclusions and per-component resolutions in `$choices` before the final preview. Review replacements and deletions before applying. Standard installs two skills per layout. Preserve previously selected profiles.
2. Verify `$result.Status -eq 'ok'` and `docs/efes/manifest.json` exists. Report degraded installs and unverified client discovery separately.
3. If `$result.Transaction.Backup` is non-empty, report the backup path and the exact undo command:

   ```powershell
   & (Join-Path $efes 'scripts/Restore-Efes.ps1') -Path $project -Backup $result.Transaction.Backup
   ```

   Note that adding `-Apply` executes the rollback.
4. If `cargo` is on `PATH` and `efesmap` is not yet available, offer to install it via `& (Join-Path $efes 'scripts/Install-EfesMap.ps1')`.
5. If `<project>/.agents/skills/smart-routing/Start-Session.ps1` exists, run it as a quick smoke check (or fall back cleanly if the host restricts execution).
6. Finish based on mode:
   - **Current project**: summarize installed/updated files, preserved or merged conflicts, and any remaining `ConflictDetails`. Note that a fresh session may be needed if the client cached old rules. Do not commit or push unless asked.
   - **New project**: immediately summarize `docs/memory/context.md` and propose the smallest useful first step plus how to test it.
