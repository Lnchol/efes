---
name: efes-code-map
description: Use when setting up, refreshing, or querying the project's local Graphify code map, especially when code relationships matter or the map is pending.
---

# Efes code map

Use the installed Graphify CLI from the project root. Keep progress and decisions in the Markdown handoff under `docs/memory/`.

- Build with `graphify extract . --code-only` and check for a nonempty `graphify-out/graph.json`. This mode indexes code locally. If the project already uses Graphify, follow its existing settings and update routine.
- Run `graphify update .` before relying on the graph after relevant source changes or when the graph's freshness is unknown. An existing graph file or a successful `check-update` alone does not establish freshness.
- Ask about relationships with `graphify query "<symbol>" --graph graphify-out/graph.json`. Confirm important results in source.
- If the executable, source, or a working graph is missing, report the map as pending with the reason and one next action. Continue work that can be done from the source and handoff.
- Keep generated graph files out of commits. Keep setup within the project folder. Read the Graphify [installation guide](https://docs.graphify.com/open-source/installation) if the executable is missing.

Before building or updating, check that `graphify-out/` is inside the project and that it and its contents are real files and directories. Leave an existing link or redirected output path in place and report it as a blocker.
