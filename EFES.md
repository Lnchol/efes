# Apply Efes

Start in the target project. Read its current rules and inspect its files. If the goal is unclear, ask one question about the intended outcome. If the goal is already clear, go straight to setup.

## 1. Set up the project

Run the helper from this Efes checkout, passing the target folder and the user's goal as data. On Windows, use PowerShell.

```powershell
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<target project folder>' -Goal '<project goal>'
```

Apply Efes to the target the user opened. If the source checkout is unavailable, ask for its path or use the official [Efes repository](https://github.com/Lnchol/efes). Work from a reviewed checkout of the source. Do not run setup in a guessed project folder.

The helper creates missing rules, the handoff, and native skill folders. It preserves existing versions and reports incompatible paths. It tries to build the local Graphify code map using the installed executable. It returns `Added`, `Preserved`, `Conflicts`, and `Map`. Recheck the result, including any project-local instructions that differ from Efes.

## 2. Give the user a next action

- For an existing project, honor its current rules. Keep its notes and skill versions. Flag any important conflict and continue with compatible work.
- Use smart-routing before assigning workers and wrap-session at handoff. In existing projects, respect local guidance about skill use.
- Open a fresh session in the target project if the current session has cached its skill list. Use the project-local skills and read the handoff in `docs/memory/`.
- If `Map.Status` is `pending`, report the reason and its one next action. Use `efes-code-map` to build or refresh it later. Keep `graphify-out/` out of commits.
- State the first useful action toward the user's goal. Ask one direct question with a recommendation only if a decision changes that action.

For local Superpowers references such as `superpowers:systematic-debugging`, load the corresponding project skill by its plain name or read its local `SKILL.md`. Use workflows the client supports. Keep all setup changes in the project folder.

The [project interview](./docs/process/project-interview.md) is a reference for choices that arise. The repository also includes optional [process and architecture guidance](./docs/README.md).
