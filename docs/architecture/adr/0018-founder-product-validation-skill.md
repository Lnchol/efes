# ADR-0018 — Optional native Founder skill with explicit project-intent gating

## Status

Accepted

## Decision

Add a small, native `founder` skill (`skills/founder/`) with lazy-loaded domain/task references, explicit Codex-only invocation (`allow_implicit_invocation: false`), a sibling declarative routing table (`skills/smart-routing/founder-routes.json`), and a Git-tracked project-intent config (`docs/memory/project.json`, `schemaVersion: 1`).

Default Founder to **off** for `personal_internal`, `unknown`, and missing configs (including EFES itself). Activate only on eligible `commercial_product` or `external_user_product` projects (or explicit one-off user opt-in) for product strategy, positioning/marketing, synthetic user research, or milestone review — never on routine maintenance. Keep `design-chief` as the single design reviewer, `webapp-testing` as the owner of observed runtime evidence, and engineering agents as owners of code and validation gates.

## Consequences

- Downstream commercial products (e.g., CMM/MeasureMate, EKIptv) gain structured, low-overhead product and synthetic-user feedback with zero external dependencies and strict `[Observed]` vs `[Simulated]` honesty boundaries.
- EFES itself and unknown/personal projects incur zero Founder body context overhead and zero unwanted marketing chatter.
- Existing `design-routes.json` and upgrade hashes in `scripts/Apply-Efes.ps1` remain backward compatible. See [founder-skill.md](../../features/founder-skill.md).
