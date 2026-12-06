# Efes

Efes helps Codex, Antigravity, and Claude Code decide when to delegate and pick a current worker model and effort for the assignment. It works as a starter in new folders and active repositories.

## Start

Open the target Git repository in Windows Codex and use the [one-line bootstrap instruction](./docs/features/project-bootstrap.md) with an approved EFES commit. The installer adds compatible project files and preserves existing rules, skills, and notes.

For setup from a reviewed local checkout, see [EFES.md](./EFES.md). See [How to use Efes](./HOW-TO-USE.md) for handoff and routing.

## What you get

- [Smart Routing](./skills/smart-routing/SKILL.md) verifies the newest eligible model generation and at least high reasoning effort for every delegated assignment. Small or coupled work stays in the lead session.
- [Impeccable Design Chief](./skills/design-chief/SKILL.md) shapes interface flows and reviews usability, accessibility, and visual finish.
- Project rules and native skill folders for all three tools.
- Grilling, Ponytail, Superpowers, and the Graphify code-map skill. See [the skill catalog](./skills/README.md).
- A shared Markdown handoff with the goal, progress, decisions, blockers, and next action.
- A local Graphify map and one bounded query at the start of every coding task. Efes offers to install the CLI when needed and uses targeted search while the map is pending.

## Maintain Efes

The [spec](./docs/features/universal-project-starter.md) describes setup behavior and how to verify it. Run the regression suite from this repo with PowerShell.

```powershell
& ./tests/Test-Efes.ps1
```

Efes's license is in [LICENSE](./LICENSE). Vendored components carry their own notices.
