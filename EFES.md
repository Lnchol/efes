# Install EFES with an agent

Open the **target project** (or an empty folder) in your coding assistant. Use a separate, reviewed checkout of EFES. For one-phrase setup across future projects, install [`skills/efes-install`](./skills/efes-install/SKILL.md) once via `scripts/Install-EfesGlobal.ps1`.

## Copy this prompt

With `efes-install` installed globally, say `implement efes into my current project` or `implement efes and begin new project`. Without prior setup, paste:

```text
Implement EFES from https://github.com/Lnchol/efes into my current project.
Follow EFES.md in the starter. Preview first, let me resolve any conflicts,
verify the installation, and do not commit, push or publish.
```

## Instructions for the agent

Follow this exact flow (matching [`skills/efes-install/SKILL.md`](./skills/efes-install/SKILL.md)):

1. **Detect mode (current vs new project):**
   - **Current project** (default when non-empty): confirm the active workspace root, inspect Git status (if a repo) and existing `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.gitignore`, and `docs/memory/`. Infer a draft 1-sentence goal from docs or manifests; ask at most 1 focused question if unclear.
   - **New project** (empty folder, or explicitly requested): use the empty workspace or ask 1 concise question for new folder path/name and 1-sentence goal. Create the directory (and offer/run `git init` if appropriate).
2. **Locate the EFES starter** — check in order for a folder containing `scripts/Apply-Efes.ps1`:
   1. `%LOCALAPPDATA%/EFES/config.json` (`starterPath`)
   2. `$env:EFES_HOME`
   3. `$HOME/efes-starter`
   4. Current workspace (if it contains `scripts/Apply-Efes.ps1`; keep starter and target separate)
   If none is found, ask brief confirmation before cloning `https://github.com/Lnchol/efes.git` into `$HOME/efes-starter` (or the user's preferred path).
3. **Dry-run preview:** Run `Apply-Efes.ps1 -Path $project -Goal $goal -DryRun`. Inspect `Status`, `Error`, `UpdatePlan.Items`, `Conflicts`, and `ConflictDetails`. Stop on `error` or an incompatible plan.
4. **Guided conflict resolution:**
   - If `ConflictDetails` is empty, proceed directly to apply.
   - Otherwise present a concise table of `Path`, `Kind`, `Reason`, and `RecommendedAction` and offer:
     - **Merge** (`-ResolveConflicts Merge`, recommended for existing projects with custom rules) — preserves user rules, adds/updates the `<!-- EFES:START -->` ... `<!-- EFES:END -->` block in `AGENTS.md`, adopts `@AGENTS.md` in `CLAUDE.md` and `Read and follow [AGENTS.md](./AGENTS.md).` in existing `GEMINI.md`, merges missing `.gitignore` entries under `# EFES`, and keeps modified skills and `docs/memory/*` safe.
     - **Preserve** (`-ResolveConflicts Preserve`) — installs compatible files and leaves all conflicting paths untouched.
     - **Overwrite with backup** (`-ResolveConflicts Overwrite`) — replaces conflicting managed rules (`AGENTS.md`, `CLAUDE.md`) and managed skills with an automatic recovery backup, and adopts the pointer in existing `GEMINI.md` without deleting user text (never overwrites `docs/memory/context.md`, `progress.md`, `decisions.md`, or `project.json`).
     - **Exclude components** via `-ExcludeComponents <id,...>`.
   - Wait for the user's choice before applying when conflicts exist.
5. **Apply, verify, and kickoff:**
   - Preview again using the chosen options. Review `FilePlan` including deletes, then run `Apply-Efes.ps1` with identical options and `-ExpectedPlan $preview.PlanHash`. Verify `Status -eq 'ok'` and that `docs/efes/manifest.json` exists. Report conflicts, readiness and actual client evidence separately.
   - If `$result.Transaction.Backup` is present, report it with the exact `Restore-Efes.ps1 -Path $project -Backup <backup>` preview command (add `-Apply` to revert).
   - If `cargo` is on `PATH` and `efesmap` is unavailable, offer `scripts/Install-EfesMap.ps1`.
   - Run `.agents/skills/smart-routing/Start-Session.ps1` as a smoke check if present.
   - **Current project:** summarize installed/updated files and preserved/merged conflicts, note fresh-session reload if the client cached rules, and never commit or push unless asked.
   - **New project:** immediately summarize `docs/memory/context.md` and propose the smallest useful first step and test plan.
