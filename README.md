# EFES

[![Windows CI](https://github.com/Lnchol/efes/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Lnchol/efes/actions/workflows/ci.yml)

Give Codex, Claude Code and Antigravity a shared set of project instructions, reusable skills and a handoff for the next session. EFES works in an empty folder or alongside an existing codebase.

[Set up a project](#quick-start) · [Ask an agent to install EFES](./EFES.md) · [Update or troubleshoot](./HOW-TO-USE.md) · [Develop EFES](./docs/README.md)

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
```

Continue when the status is `planned` and you understand the proposed changes. If you see existing rules or modified skills, [review conflicts](./HOW-TO-USE.md#existing-projects) first.

### 4. Apply and verify

```powershell
$result = & $setup -Path $project -Goal $goal
$result | Format-List Status, Error, Conflicts
Test-Path -LiteralPath (Join-Path $project 'docs/efes/manifest.json')
```

Look for `ok`, an empty conflict list and `True`. Review the changes in your project. EFES records the installation in the manifest and puts the project goal in `docs/memory/context.md` when creating that file.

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
| Update or roll back an installation | [Maintenance guide](./HOW-TO-USE.md#updates-and-recovery) |
| Change EFES itself | [Repository map and tests](./docs/README.md) |

See the [changelog](./CHANGELOG.md), [security policy](./SECURITY.md) and [license](./LICENSE). Vendored components carry their own notices.
