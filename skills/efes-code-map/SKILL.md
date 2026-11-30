---
name: efes-code-map
description: Use to set up, refresh, or troubleshoot the local Graphify code map.
---

# Efes code map

Start with a file name or symbol from the task. Run the bundled command from the project root with PowerShell, using the directory that contains this skill.

```powershell
& '<skill directory>/Query-CodeMap.ps1' -Query '<file name or symbol>'
```

- Make one focused query before opening source when the map covers the current checkout. If the client denies the command, use targeted search for the rest of the session. Use graph hits to pick which files or lines to read. Confirm important paths and relationships in source. Keep the full graph and report out of the model context.
- If the map is absent, incomplete, a query misses, or the answer cannot narrow the work, use targeted source search. When freshness is unknown or sources were added, moved, or changed, refresh where safe or use the same fallback.
- For a new map use the Efes setup helper. To refresh, confirm the project Git rules exclude `graphify-out/`, Git tracks no files there, the output is local and contains no linked paths, and existing project settings allow the update. From the project root, dot-source the bundled `GraphifyCli.ps1`, resolve the executable with `Get-EfesGraphify`, and run `Invoke-EfesGraphify $executable @('update', '.')`. Set `GRAPHIFY_OUT` to `graphify-out` for that call and restore it afterward. Check the result's exit code and output. If Graphify retained the old graph or the changed sources are missing, use targeted search.
- Pass source-confirmed file and symbol references to workers. Reuse them for the same task unless the scope changes.

Keep progress and decisions in `docs/memory/`. If setup reports Graphify missing, offer to install it through Efes. [Graphify CLI reference](https://docs.graphify.com/open-source/configuration/cli)
