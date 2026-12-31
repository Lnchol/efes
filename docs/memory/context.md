# Context

Efes is a starter for new and existing projects with coordination by the main agent. `EFES.md` is the entry point. The PowerShell helper adds project notes, rules, and native skills while retaining existing files. The project interview remains optional.

## Optional skills

- `starter-check` for diagnosing starter installation and readiness.
- `efes-code-map` for efesmap setup or index recovery.
- `efes-install` (`skills/efes-install/SKILL.md` + `scripts/Install-EfesGlobal.ps1`) for one-phrase global setup.

## Project notes

- [Portable setup](../features/reliable-efes.md) uses Standard for new installs and Full for pre-profile receipts. Use `scripts/Efes.ps1` for plans, local updates, doctor, uninstall and rollback. `FilePlan` and `PlanHash` describe the reviewed operations. A client still needs live discovery and startup checks.
- Rust efesmap provides branch-local evidence, bounded context estimates, Git change impact, candidate tests and optional routing suggestions. Keep deployment and live session validation separate from fixture results.
- The [EVREN text worker](../features/evren-worker.md) is a disabled, mock-tested adapter. The Head Ant controls live work.
- The main agent is the Head Ant and decides whether delegation helps. No mandatory Intake or worker presets.
- Use `smart-routing` for material UI changes, standalone design review, programmatic video, browser QA, and eligible Founder product/user reviews. The [design route table](../../skills/smart-routing/design-routes.json) selects the Chief and design advisors; [founder-routes.json](../../skills/smart-routing/founder-routes.json) gates the optional [Founder skill](../../skills/founder/SKILL.md) by `docs/memory/project.json` (disabled for EFES itself via `personal_internal`). Apply roles inline by default. Assess design readiness by clarity, accessibility, and professional finish, using rendered evidence when available.
- Project skill sources live under `skills/`. Superpowers is pinned to v7.0.2. Apply the helper to generate native copies.
- Git-tracked notes hold project goals, decisions and next actions. Use efesmap for unfamiliar symbols and read known files directly. Reuse verified references in Smart Routing.
- The [Windows Codex bootstrap](../features/project-bootstrap.md) stages an approved installer before calling `scripts/Apply-Efes.ps1`. Apply owns fresh installs, `-DryRun`/`-Mode Check` plans, and safe transactional updates tracked in `docs/efes/manifest.json`. See [self-update.md](../features/self-update.md).
- The [Windows Codex readiness check](../features/project-readiness.md) combines the pinned plan, native project skill discovery, a startup rule preview, and active chat freshness. Use `scripts/Test-EfesReady.ps1` for the standalone check.
- Run `./tests/Test-Efes.ps1` for setup, compatible rules, and install states. Add `-WithEfesMap` to check real build, refresh, query, stale fallback, and Git output protection.
- Earlier Codex and Antigravity CLI work observed skill discovery. Claude Code bundle evidence is on disk. For EFES v1 one-paste acceptance, the latest Windows Codex trial verified PowerShell and the approved source pin. The documented invocation and the diagnostic local Git fetch both failed. See the [release handoff](../features/efes-v1-release-candidate.md).
- [efesmap](../features/efesmap.md) runs locally as a Rust binary (`v2.0.0`) with workspace-local gitignored `.efesmap/` and `docs/memory/checkpoints/.state/` storage. Checkpoints are private and scoped by branch and checkout. Prompt activation depends on the client following project instructions.
