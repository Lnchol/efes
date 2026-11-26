# Efes

Efes is a project starter for Codex, Antigravity, and Claude Code. It works in new folders and active repositories. It keeps the first run small, then asks one focused question when an answer affects the next step.

## Start

Open the target project in your coding assistant and say:

> Apply Efes to this project using `<path to your Efes checkout>`. My goal is to plot CSV data.

The assistant follows [EFES.md](./EFES.md) and uses the Windows PowerShell helper to add missing project files. It keeps existing rules, skills, and notes. See [How to use Efes](./HOW-TO-USE.md).

## What you get

- Project rules and native skill folders for all three tools.
- Grilling, Ponytail, Superpowers, and the Graphify code-map skill. See [the skill catalog](./skills/README.md).
- A shared Markdown handoff with the goal, progress, decisions, blockers, and next action.
- A local Graphify code map when Graphify and code are available. If the map is pending, project setup continues.

## Maintain Efes

The [spec](./docs/features/universal-project-starter.md) describes setup behavior and how to verify it. Run the regression suite from this repo with PowerShell.

```powershell
& ./tests/Test-Efes.ps1
```

Efes's license is in [LICENSE](./LICENSE). Vendored components carry their own notices.
