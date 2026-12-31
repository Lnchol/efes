# Using EFES

## Set up a project

Choose [one-phrase agent setup](./README.md#one-phrase-agent-setup), the [PowerShell quick start](./README.md#quick-start), or [give your agent the setup prompt](./EFES.md). All three use the same local installer. Keep the starter checkout separate so you can reuse it across projects.

### Global one-phrase skill (`Install-EfesGlobal.ps1`)

Run `scripts/Install-EfesGlobal.ps1` once per machine so Codex, Claude Code and Antigravity recognize `"implement efes"` phrases in any folder:

```powershell
& (Join-Path $efes 'scripts/Install-EfesGlobal.ps1')
```

- Installs `skills/efes-install` into `~/.agents/skills/efes-install` and `~/.claude/skills/efes-install` only. It intentionally skips `~/.gemini/config/skills/` to avoid duplicate skill warnings in `Check-SkillBudget.ps1`.
- Writes `%LOCALAPPDATA%/EFES/config.json` (`{ "schemaVersion": 1, "starterPath": "<full path>" }`) as UTF-8 without BOM so agents automatically find your starter checkout.
- Supports `-DryRun` (preview without writing), `-Targets Agents|Claude`, `-StarterPath <path>`, and `-Uninstall`.
- To remove the global skill and config without touching sibling skills:

```powershell
& (Join-Path $efes 'scripts/Install-EfesGlobal.ps1') -Uninstall
```

## Portable profiles

| Profile | Native skills |
|---|---|
| Standard | Smart Routing and efesmap |
| Minimal | No local skills |
| Advanced | Standard plus debugging, test-driven development, verification and starter diagnostics |
| Product | Standard plus design, frontend, Founder and web testing. Founder eligibility still applies. |
| Research | Standard plus handoff and verification |
| Legacy | Smart Routing and starter diagnostics |
| Full | All bundled starter skills, including Superpowers |

New projects default to Standard. Pre-profile receipts retain Full for compatibility. The pinned Windows Codex bootstrap has separate wiring. Choose a profile with `-Profile`. Use `-IncludeComponents` to add or re-enable a component. An exclusion skips management and may leave an older copy discoverable. Review `excluded_present` warnings. Use `-PruneExcluded` in a preview and approved apply to remove only unchanged files recorded as created by this installer. Existing edits and older files without creation records stay on disk.

Run these examples from a trusted EFES checkout with `$project` set to the target root.

```powershell
& ./scripts/Efes.ps1 doctor -Path $project -Client Codex
$options = @{ Path=$project; Profile='Standard'; Resolution=@{'instructions:AGENTS.md'='Merge'} }
$plan = & ./scripts/Efes.ps1 plan @options
$plan.FilePlan | Format-Table Path,Action,Before,After
# After reviewing the exact changes
$result = & ./scripts/Efes.ps1 apply @options -ExpectedPlan $plan.PlanHash
```

`check` and `plan` are read-only. `update` applies the trusted checkout. Use `Apply-Efes.ps1` directly for upstream selection and release pinning. Keep the same shell and options between preview and apply. Each file change carries exact SHA-256 digests. A missing digest means the file is absent. `PruneIfEmpty` lists directory cleanup candidates. Decline an unexpected change and generate a new preview.

For removal, inspect `$u = & ./scripts/Efes.ps1 uninstall -Path $project`, then use `$r = & ./scripts/Efes.ps1 uninstall -Path $project -ExpectedPlan $u.PlanHash`. Removal preserves notes, ignore entries, license notices, user-created files, modified files and empty folders. Review retained pointer lines and customized rules. Preview recovery with `& ./scripts/Efes.ps1 rollback -Path $project -Backup $r.Transaction.Backup`. Add `-Apply` to restore. Rollback refuses files changed since the transaction.

Doctor checks the chosen layout, proposed repairs, instructions and known metadata. `DEGRADED` means issues were found. `UNVERIFIED` leaves live session behavior open. Choose Codex, Claude or Antigravity explicitly for host estimates. The startup helper defaults to Codex. Estimates exclude unobserved plugins, subagent metadata, MCP and host tokenization.

## Existing projects

A preview can show `planned` alongside conflicts. Inspect both `$preview.Conflicts` (backward-compatible string list) and `$preview.ConflictDetails` (structured items returned on all modes with `Id`, `Path`, `Kind`, `Reason`, `RecommendedAction`, and `ResolvableWith`).

`Kind` values: `existing_custom_rules`, `locally_modified_skill`, `unknown_skill`, `obsolete_component`, `tracked_deletion`, `invalid_json`, `incompatible_path`, `excluded_present`, and `missing_dependency`.

`ResolvableWith` lists applicable actions: `Merge`, `Overwrite`, `Preserve`, `ExcludeComponents`, or `Manual`.

### Conflict resolution (`-ResolveConflicts`)

Pass `-ResolveConflicts` to `scripts/Apply-Efes.ps1` when existing files conflict with starter-managed files:

| Mode | Behavior |
| --- | --- |
| `Preserve` (default) | Installs compatible files and leaves every conflicting path untouched. Check `$result.Conflicts` even when `Status` is `ok`. |
| `Merge` | Recommended for existing projects with custom rules. Appends or updates EFES startup rules inside an idempotent `<!-- EFES:START -->` ... `<!-- EFES:END -->` block in custom `AGENTS.md`, adopts `@AGENTS.md` (recognizing `@AGENTS.md` and `@./AGENTS.md`) in custom `CLAUDE.md`, and adopts `Read and follow [AGENTS.md](./AGENTS.md).` (recognizing that line, `@AGENTS.md`, or `@./AGENTS.md`) in an existing `GEMINI.md` without altering existing user text. `GEMINI.md` is only touched when it already exists. Keeps locally modified skills and `docs/memory/*` safe. On repeat runs under `Merge`, only the content inside the marker block is updated. |
| `Overwrite` | Transactionally replaces conflicting managed rules (`AGENTS.md`, `CLAUDE.md`) and managed skills after saving a recovery backup via `Save-EfesRecovery` so `Restore-Efes.ps1` can revert cleanly, and adopts the pointer in existing `GEMINI.md` without deleting user text. Never overwrites `docs/memory/context.md`, `progress.md`, `decisions.md`, or `project.json`. |

- **Automatic `.gitignore` merge:** When a regular `.gitignore` already exists, `Apply-Efes.ps1` appends only the missing EFES entries (`/docs/memory/checkpoints/`, `/.efesmap/`, `/.efes-update-*/`) under a `# EFES` comment, preserving existing line endings (LF/CRLF). Repeat runs are a no-op. Symlinked, deleted, or unwritable `.gitignore` files are reported as conflicts.
- **Explicit rule adoption (`-AdoptRules`):** Still supported for targeting specific files (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`). Review the diff afterward.
- **Skill budget checks (`Check-SkillBudget.ps1`):** `Apply-Efes.ps1` installs the core skills and `superpowers/*` bundle by default, while `Check-SkillBudget.ps1` flags project-local `skill:*` manifest entries beyond `efes-code-map` and `smart-routing` as `LOCAL_EFES_BLOAT` unless excluded via `-ExcludeComponents`. Keep `efes-install` global (`~/.agents/skills` and `~/.claude/skills` only — never `~/.gemini/config/skills/`).
- **Keep your handoff:** If you already have project notes, check the goal in `docs/memory/context.md` yourself. Existing notes take precedence over `-Goal`.
- **Choose a project type:** Pass the same `-ProjectIntent` to preview and apply. Options are `unknown` (default), `personal_internal`, `commercial_product` and `external_user_product`. See [Founder eligibility](./docs/features/founder-skill.md).

## Project files

| In your project | What to use it for |
| --- | --- |
| `AGENTS.md` | Shared project rules and session startup |
| `CLAUDE.md` | Claude Code import where compatible |
| `.agents/skills/` and `.claude/skills/` | Local skill instructions for supported clients |
| `docs/memory/context.md` | Project goal and lasting constraints |
| `docs/memory/progress.md` | Recent work, open issues and next action |
| `docs/memory/decisions.md` | Decisions worth carrying into future sessions |
| `docs/efes/manifest.json` | Installed components, versions and exclusions |

### Assign work

Ask for a concrete outcome and a way to verify it. For example, “Add a search box to the notes list. Test empty queries and keyboard navigation.” For a design review, try “Use design-chief to review the settings flow.”

### Resume work

At the end of a session, ask the agent to record what changed, what passed and what remains. In a new session, say “Read the project handoff, check the current files and continue with the next action.”

If skills are missing, reopen the project in a fresh session. Check the installed skill folders and manifest exclusions. Use [starter-check](./skills/starter-check/SKILL.md) if available.

## Optional code index

With Rust and Cargo installed, run this once using the quick-start variables. Then refresh from the target project.

```powershell
& (Join-Path $efes 'scripts/Install-EfesMap.ps1')
& (Join-Path $project '.agents/skills/efes-code-map/Update-CodeMap.ps1') -Daily -Path $project
```

If the wrapper is excluded or the binary is unavailable, use source search. See [efesmap setup and recovery](./docs/features/efesmap.md).

## Updates and recovery

Review the new EFES checkout, then repeat the [preview and apply steps](./README.md#3-preview-the-changes) for the same project. Inspect locally modified files before applying. Keep the manifest and any recovery backup.

If `$result.Transaction.Backup` contains a path, preview the restore before deciding whether to undo the installation.

```powershell
$backup = $result.Transaction.Backup
if ($backup) {
    & (Join-Path $efes 'scripts/Restore-Efes.ps1') -Path $project -Backup $backup
}
```

Check the reported project root and file count. Add `-Apply` to the restore command only when you intend to revert those changes. If setup was interrupted, preserve the journal and backups. Consult [update and rollback details](./docs/features/self-update.md#provenance-caching-and-transactional-rollback).

## Advanced Windows Codex bootstrap

The [pinned bootstrap](./docs/features/project-bootstrap.md) is a separate workflow for a previously approved commit. Its readiness codes apply to that workflow. The following v1 trial is historical. Use the local quick start for a new installation.

Windows + Codex is the first acceptance target. The real CLI trial verified the `1.2.0` pin. The documented invocation hit a shell policy rejection, and a diagnostic retry hit a Windows denial in the installer's local Git fetch. Windows Codex Desktop, Claude Code, and Antigravity remain unverified for one-paste setup. [Real-client evidence](./docs/features/project-bootstrap-client-acceptance.md#candidate-120-real-windows-codex-run-after-mxc)

1. Open the target Git repository at its root in a signed-in Windows Codex session. Use Git for Windows on `PATH` and Windows PowerShell 5.1 or PowerShell 7. The owning Codex CLI supplies the native readiness checks. The session needs permission to launch PowerShell, access the approved Git source, use temporary staging, and write compatible files in the project.
2. Use the same independently approved full EFES commit in both places in the [one-line instruction](./docs/features/project-bootstrap.md). The launcher stages the reviewed payload and supports a clean target with no EFES checkout. For offline development, use the same launcher with the reviewed local checkout containing that exact commit.
3. Review the installation conflicts and the separate readiness report. Preserve customized files and follow the reported next action.

### Exact instruction submitted in the Windows CLI trial

```text
Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `cdeeabb4790d1282909c10b12ff170646864dee9`. Read `https://github.com/Lnchol/efes/blob/cdeeabb4790d1282909c10b12ff170646864dee9/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `Maintain a small local notes project.` as literal data. Report readiness and any required next action.
```

### Readiness and recovery

| Outcome | What to do |
| --- | --- |
| `READY` (verifier exit `0`) | Proceed once all applicable required identity and runtime checks pass. The [example report](./docs/features/project-readiness.md) uses controlled fixture evidence. |
| `NOT READY` (exit `1`) | Follow the affected row's `NextAction`. For a preserved conflict, review and reconcile the reported paths before verifying again. |
| `RESTART REQUIRED` (exit `2`) | Open a fresh Codex chat at the same project root and rerun the documented invocation with `$verifyOnly = $true`. Confirm the fresh result before proceeding. |
| PowerShell launch blocked | Use a Windows Codex session already authorized to launch PowerShell and access the approved source and scoped project paths. A failure before launch produces no verifier result. |
