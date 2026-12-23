# EFES documentation

To install EFES in another project, use the [quick start](../README.md#quick-start) or [agent prompt](../EFES.md). For an existing installation, see [daily use and recovery](../HOW-TO-USE.md).

## Develop EFES

Start with the [repository rules](../AGENTS.md) and [code map](./architecture/repo-map.md). Edit the source files in this checkout. The installer generates client copies in target projects.

| Change | Source | Check |
| --- | --- | --- |
| Setup and project instructions | [Installer](../scripts/Apply-Efes.ps1) · [Templates](../templates/project/) | `Core`, `Rules` |
| Pinned installation and readiness | [Bootstrap](./features/project-bootstrap.md) · [Readiness](./features/project-readiness.md) | `Bootstrap` |
| Updates and file preservation | [Update logic](../scripts/EfesUpdate.ps1) · [Recovery](./features/self-update.md) | `Update`, `Safety` |
| Skills and task routing | [Skill sources](../skills/) · [Selection](./features/skill-selection.md) | [Design](./features/design-advisor-routing.md) or [Founder](./features/founder-skill.md) |
| Code indexing | [Rust source](../tools/efesmap/) · [Indexing guide](./features/efesmap.md) | `EfesMap` |

Run a focused check from the EFES root. Replace `Core` with the relevant scope. Omit `-Scope Core` for the full starter suite.

```powershell
& ./tests/Test-Efes.ps1 -Scope Core
```

See the [validation policy](./process/efes-dev-policy.md) for when to run each check and [CI workflow](../.github/workflows/ci.yml) for the Windows test matrix.

## Reference

- **Product** — [Vision](./product/vision.md) · [Roadmap](./product/roadmap.md) · [Starter specification](./features/universal-project-starter.md)
- **Architecture** — [Overview](./architecture/overview.md) · [Stack](./architecture/stack.md) · [Decisions](./architecture/adr/)
- **Contributing** — [Workflow](./process/workflow.md) · [Conventions](./process/conventions.md) · [Security](./process/security.md) · [Definition of done](./process/definition-of-done.md)
- **Agent sessions** — [Session protocol](./process/ai-session-protocol.md) · [Model routing](./process/model-routing.md) · [Project context](./memory/context.md) · [Progress](./memory/progress.md)
- **History** — [Changelog](../CHANGELOG.md) · [Windows bootstrap trials](./features/project-bootstrap-client-acceptance.md)
