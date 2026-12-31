# EFES

[![Windows CI](https://github.com/Lnchol/efes/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Lnchol/efes/actions/workflows/ci.yml)

Give Codex, Claude Code and Antigravity a shared set of project instructions, reusable skills and a handoff for the next session. EFES works in an empty folder or alongside an existing codebase.

Fresh portable installations use **Standard** with `smart-routing` and `efes-code-map` in each native layout. Existing installations retain their profile. See [profiles, diagnostics and removal](./HOW-TO-USE.md#portable-profiles) and [local evidence and test selection](./docs/features/reliable-efes.md#working-with-evidence).

[One-phrase setup](#one-phrase-agent-setup) · [Manual quick start](#quick-start) · [Agent instructions](./EFES.md) · [Update or troubleshoot](./HOW-TO-USE.md) · [Develop EFES](./docs/README.md)

## One-phrase agent setup

Install the global `efes-install` skill **once per machine**, then set up any project with a single sentence.

```powershell
$efes = Join-Path $HOME 'efes-starter'
git clone https://github.com/Lnchol/efes.git $efes
& (Join-Path $efes 'scripts/Install-EfesGlobal.ps1')
```

Then open any folder in Codex, Claude Code or Antigravity and say:

- **Existing project:** `implement efes into my current project`
- **New project:** `implement efes and begin new project`

The agent locates your starter via `%LOCALAPPDATA%/EFES/config.json`, previews changes with `-DryRun`, walks you through any `ConflictDetails`, applies your chosen resolution, and verifies `docs/efes/manifest.json`.

### Zero-install one-liner (no prior setup)

If you have not installed `efes-install` yet, paste one of these directly into your agent session:

- **Existing project:** `Implement EFES from https://github.com/Lnchol/efes into my current project.`
- **New project:** `Implement EFES from https://github.com/Lnchol/efes and begin a new project: <goal>.`

## Quick start

Use **Git and PowerShell 7 or Windows PowerShell 5.1** on Windows. The optional code indexer needs Rust. You can start without it.

### 1. Get the starter once

Clone EFES outside your project. Review the checkout before running its scripts. If you already have a trusted copy, skip the clone and point `$efes` at that folder.

```powershell
$efes = Join-Path $HOME 'efes-starter'
git clone https://github.com/Lnchol/efes.git $efes
```

### 2. Choose your project

**New project** — choose a folder name and run this in the same PowerShell window.

```powershell
$project = (New-Item -ItemType Directory -Path "$HOME/my-project" -ErrorAction Stop).FullName
```

**Existing project** — open its root in PowerShell and run this instead. If you opened a new window, set `$efes` again.

```powershell
$project = (Get-Location).Path
```

### 3. Preview the changes

Replace the example goal with yours. Check the target folder and any conflicts before continuing. This preview leaves the project untouched.

```powershell
$setup = Join-Path $efes 'scripts/Apply-Efes.ps1'
$goal = 'Build a notes app that works offline.'
$project
$preview = & $setup -Path $project -Goal $goal -DryRun
$preview | Format-List Status, Error, Conflicts
$preview.UpdatePlan.Items | Format-Table Id, State, Action
$preview.FilePlan | Format-Table Path, Action, Before, After
$preview.ConflictDetails | Format-Table Path, Kind, Reason, RecommendedAction
```

Continue when the status is `planned` and you understand the proposed changes. If you see existing rules or modified skills, [review conflicts](./HOW-TO-USE.md#existing-projects) first.

### 4. Apply and verify

```powershell
if ($preview.Status -ne 'planned' -or !$preview.PlanHash) { throw 'Review preview before applying.' }
$result = & $setup -Path $project -Goal $goal -ExpectedPlan $preview.PlanHash
$result | Format-List Status, Readiness, Error, Conflicts
Test-Path -LiteralPath (Join-Path $project 'docs/efes/manifest.json')
```

For existing projects with custom rules, pass `-ResolveConflicts Merge` to **both** preview and apply. Review the final preview after changing options. Look for `ok`, an empty conflict list and `True`. EFES records the installation in the manifest and puts the project goal in `docs/memory/context.md` when creating that file. Client discovery stays unverified until tested in the client.

### 5. Start your first session

Open **your project folder** in a fresh agent session. Try this prompt.

> Read AGENTS.md and docs/memory/context.md. Summarize the project goal, propose the smallest useful first change and explain how you would test it.

For later sessions, ask the agent to read `docs/memory/progress.md` and continue from the next action.

## Where to go next

| I want to… | Start here |
| --- | --- |
| Understand what EFES installed | [Project files and daily use](./HOW-TO-USE.md#project-files) |
| Pick skills for a task | [Skill catalog](./skills/README.md) |
| Enable local code search | [Optional code index](./HOW-TO-USE.md#optional-code-index) |
| Update, uninstall global skill, or roll back | [Maintenance guide](./HOW-TO-USE.md#updates-and-recovery) |
| Change EFES itself | [Repository map and tests](./docs/README.md) |

See the [changelog](./CHANGELOG.md), [security policy](./SECURITY.md) and [license](./LICENSE). Vendored components carry their own notices.
