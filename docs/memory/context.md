# Context

Efes is a starter for new and existing projects with task-based routing to current subagents. `EFES.md` is the entry point. The PowerShell helper adds project notes, rules, and native skills while retaining existing files. The optional project interview and agent templates remain available for teams that need them.

- Use skills/smart-routing/SKILL.md before worker calls. Verify the newest eligible model generation for the assignment and at least high reasoning effort for the actual role and context mode.
- Use `design-chief` for substantial interface design and independent UI review. Delegate with a verified current model and at least high effort, or apply the skill inline.
- Project skill sources live under `skills/`. Superpowers is pinned to v7.0.2. Apply the helper to generate native copies.
- Git-tracked notes hold project goals, decisions and next actions. When the local Graphify map is usable, start coding tasks with the bounded query in `AGENTS.md`. Reuse verified references in Smart Routing.
- Run `./tests/Test-Efes.ps1` for setup, compatible rules, and install states. Add `-WithGraphify` to check real build, refresh, query, stale fallback, and Git output protection.
- Codex CLI and Antigravity CLI have live discovery evidence. Claude Code bundles were verified on disk. The Claude CLI session needs authentication to finish the live check.
- The Graphify-first rollout is pending measured savings. See the [benchmark](../features/graphify-first-benchmark.md).
