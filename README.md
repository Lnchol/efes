# Efes

Efes adds project-local instructions, skills, handoff, and model routing to new and existing repositories.

## Start

Windows + Codex is the first target for the EFES v1 one-paste workflow. The latest client trial verified the source pin and reached the bootstrap, which remains blocked. See the [setup guide](./HOW-TO-USE.md#set-up-a-project) and the [release handoff](./docs/features/efes-v1-release-candidate.md) for the trial results and client matrix.

The existing `v1.0.0` release predates this workflow. The one-paste path uses an independently approved full commit. For setup from a reviewed local checkout, see [EFES.md](./EFES.md).

## What you get

The agent handling the user's main command is the Head Ant. It owns the response, decides whether delegation helps, and chooses how to coordinate the work. Respect the user's model settings and host permissions. No mandatory worker, role sequence or dispatch command.
- [Impeccable Design Chief](./skills/design-chief/SKILL.md) shapes interface flows and reviews usability, accessibility, and visual finish.
- Project rules and `.agents/skills/` for Codex, with a legacy Claude import and skill mirror where compatible.
- Grilling, Ponytail, Superpowers, and the efesmap code-map skill. See [the skill catalog](./skills/README.md).
- A shared Markdown handoff with the goal, progress, decisions, blockers, and next action.
- [efesmap](docs/features/efesmap.md) wrappers enabled by default. Install the local Rust binary once with `./scripts/Install-EfesMap.ps1`. Source search works without it.

## Maintain Efes

The [spec](./docs/features/universal-project-starter.md) describes setup behavior and how to verify it. Run the regression suite from this repo with PowerShell.

```powershell
& ./tests/Test-Efes.ps1
```

Efes's license is in [LICENSE](./LICENSE). Vendored components carry their own notices.
