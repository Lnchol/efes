# ADR-0010: Apply Efes in the project folder

## Status

Accepted.

## Decision

The user starts setup by asking the coding assistant to apply Efes. A shared PowerShell helper handles the predictable file operations on Windows. The assistant handles the goal, project decisions, and handoff. The helper adds missing files and reports conflicts. Each project's existing rules, skills, and notes take priority.

Keep the skill sources in Efes and project-local skill copies in the clients' native folders. Include complete skill bundles so references and scripts travel with them. Keep durable task state and decisions in Markdown. Build the code map locally with the installed Graphify CLI and use it as a generated view of the source. Finish setup when the map is pending.

## Consequences

One setup procedure works across the three assistants. The repo remains usable without a server, background watcher, or global plugin changes. Local skill loading and Superpowers startup must be tested in the actual clients, since a project copy does not carry plugin lifecycle hooks. The previous full interview is available as optional guidance.
