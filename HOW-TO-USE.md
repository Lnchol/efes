# How to use Efes

## Set up a project

1. Open the target Git repository at its root in Windows Codex.
2. Paste the [one-line bootstrap instruction](./docs/features/project-bootstrap.md) with your approved EFES commit and goal. The same runbook covers offline development from a reviewed local checkout.
3. Read the setup result and any conflicts. Client skill discovery is a separate check.

For an existing project, Efes adds compatible pieces and reports conflicts. The project's current files take priority. Reuse the same prompt to fill missing pieces after an interrupted setup.

## Assign work

Use [Smart Routing](./skills/smart-routing/SKILL.md) before assigning a subagent. Efes checks the assignment, the newest eligible model generation for it, and support for high reasoning effort or higher. Existing projects can reference the installed skill from their own instructions.

For interface work, say “Use `design-chief` to critique the settings flow” or name the surface you want to shape, audit, or polish. The lead can run the workflow inline or use Smart Routing to delegate an independent review to a current worker with at least high effort. Reapply Efes to add the skill to an existing project.

Use `starter-check` if setup or skill discovery is unclear.

## Resume work

Say, “Read the project handoff and continue with the next action.” The handoff is in `docs/memory/`. Record what changed, the decisions that matter, and the next action at the end of the session.

Grilling asks one question at a time. Ponytail keeps changes small. Superpowers provides workflows for work that needs more structure. Use the skill's plain name or its project-local file if the client does not recognize a plugin-qualified name. See [skill wiring](./skills/README.md).

## Build or refresh the code map

Efes offers the standalone Graphify CLI if it is missing. Start each coding task with the [Graphify skill](./skills/efes-code-map/SKILL.md) when the local map is usable. Follow the next action from setup for a pending map and use targeted source search in the meantime.

More design and governance questions are available in the [optional project interview](./docs/process/project-interview.md).
