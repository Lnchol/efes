---
name: efes-code-map
description: Use to build, refresh, or query the local Graphify code map, or to explain why the map is pending.
---

# Efes code map

Keep progress and decisions in `docs/memory/`. Use Graphify to answer questions about how the code connects.

- For first setup, ask the assistant to apply Efes. Its helper checks project paths and Git exclusions before building. In a project with an existing Graphify setup, follow that project's current configuration.
- Before running a manual build or refresh, check that output stays local, that existing output paths are real files and directories, and that a Git worktree excludes the output. Leave linked or redirected output alone and report the blocker.
- Build locally with `graphify extract . --code-only`. After relevant code changes, use `graphify update .` and check that it worked. A successful `check-update` alone does not establish freshness.
- Query with `graphify query "<symbol>" --graph graphify-out/graph.json`. If a name is ambiguous, retry with the full symbol. Confirm important relationships in source.
- If the graph is missing, stale, or blocked, give the reason and one next action. Read the relevant source and continue work that can proceed. For a missing executable, see the [Graphify installation guide](https://docs.graphify.com/open-source/installation).
