# Efes

Efes adds project-local instructions, skills, handoff, and model routing to new and existing repositories.

## Start

Windows + Codex is the first target for the EFES v1 one-paste workflow. The latest client trial verified the source pin and reached the bootstrap, which remains blocked. See the [setup guide](./HOW-TO-USE.md#set-up-a-project) and the [release handoff](./docs/features/efes-v1-release-candidate.md) for the trial results and client matrix.

The existing `v1.0.0` release predates this workflow. The one-paste path uses an independently approved full commit. For setup from a reviewed local checkout, see [EFES.md](./EFES.md).

## What you get

- Smart Office starts each project command with a small read-only Intake attempt and keeps Head Ants on the owner's chosen model. Verified Terra reads task documents at high reasoning or above when Astra or Sol leads. Assembly combines outputs when needed, QA reviews this run's changes, and Desk Ops handles explicitly authorized Git actions. [Smart Routing](./skills/smart-routing/SKILL.md) · [Office route table](./skills/smart-routing/office-routes.json)
- [Impeccable Design Chief](./skills/design-chief/SKILL.md) shapes interface flows and reviews usability, accessibility, and visual finish.
- Project rules and `.agents/skills/` for Codex, with a legacy Claude import and skill mirror where compatible.
- Grilling, Ponytail, Superpowers, and the Graphify code-map skill. See [the skill catalog](./skills/README.md).
- A shared Markdown handoff with the goal, progress, decisions, blockers, and next action.
- An optional local Graphify code map. The Windows Codex bootstrap leaves it off by default.

## Maintain Efes

The [spec](./docs/features/universal-project-starter.md) describes setup behavior and how to verify it. Run the regression suite from this repo with PowerShell.

```powershell
& ./tests/Test-Efes.ps1
```

Efes's license is in [LICENSE](./LICENSE). Vendored components carry their own notices.
