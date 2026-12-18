# Context

Efes is a starter for new and existing projects with task-based routing to current subagents. `EFES.md` is the entry point. The PowerShell helper adds project notes, rules, and native skills while retaining existing files. The optional project interview and agent templates remain available for teams that need them.

## Optional skills

- `starter-check` for diagnosing starter installation and readiness.
- `efes-code-map` for Graphify setup or index recovery.

## Project notes

- The [EVREN text worker](../features/evren-worker.md) is a disabled, mock-tested adapter. Native and CLI routing still handle live work.
- [Smart Office](../../skills/smart-routing/SKILL.md) starts every command with Intake. Keep the exact lead and up to two verified workers. Use Assembly, QA and Desk Ops as needed. See [ADR-0023](../architecture/adr/0023-smart-office.md) for effort and document gates.
- Use `smart-routing` for material UI changes, standalone design review, programmatic video, browser QA, and eligible Founder product/user reviews. The [design route table](../../skills/smart-routing/design-routes.json) selects the Chief and design advisors; [founder-routes.json](../../skills/smart-routing/founder-routes.json) gates the optional [Founder skill](../../skills/founder/SKILL.md) by `docs/memory/project.json` (disabled for EFES itself via `personal_internal`). Apply roles inline by default. Assess design readiness by clarity, accessibility, and professional finish, using rendered evidence when available.
- Project skill sources live under `skills/`. Superpowers is pinned to v7.0.2. Apply the helper to generate native copies.
- Git-tracked notes hold project goals, decisions and next actions. When the local Graphify map is usable, start coding tasks with the bounded query in `AGENTS.md`. Reuse verified references in Smart Routing.
- The [Windows Codex bootstrap](../features/project-bootstrap.md) stages an approved installer before calling `scripts/Apply-Efes.ps1`. Apply owns fresh installs, `-DryRun`/`-Mode Check` plans, and safe transactional updates tracked in `docs/efes/manifest.json`. See [self-update.md](../features/self-update.md).
- The [Windows Codex readiness check](../features/project-readiness.md) combines the pinned plan, native project skill discovery, a startup rule preview, and active chat freshness. Use `scripts/Test-EfesReady.ps1` for the standalone check.
- Run `./tests/Test-Efes.ps1` for setup, compatible rules, and install states. Add `-WithGraphify` to check real build, refresh, query, stale fallback, and Git output protection.
- Earlier Codex and Antigravity CLI work observed skill discovery. Claude Code bundle evidence is on disk. For EFES v1 one-paste acceptance, the latest Windows Codex trial verified PowerShell and the approved source pin. The documented invocation and the diagnostic local Git fetch both failed. See the [release handoff](../features/efes-v1-release-candidate.md).
- Graphify-first default rollout is **No-Go** (keep strictly optional, no mandatory dependency): on 4 completed Codex ready-map pairs (`graphifyy==0.9.120`), indexed runs used +16.77% total tokens and +6.41% wall time at equal sensitivity-graded correctness before Codex hit account quota on stale/absent pairs; Claude Code live runs remain blocked on sign-in. See [graphify-client-evaluation.md](../features/graphify-client-evaluation.md). When a local map is used, refresh it atomically via `Update-CodeMap.ps1` (`-Rebuild` for clean rebuild); see [incremental-indexing.md](../features/incremental-indexing.md).
