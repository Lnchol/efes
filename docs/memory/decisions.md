# Decisions

> One short line per locked decision, newest on top, linking its ADR.

- [ADR-0028](../architecture/adr/0028-local-evidence.md) keeps the shared transaction plan in PowerShell, defaults portable installs to two skills, and makes Rust evidence and routing advisory.
- [ADR-0027](../architecture/adr/0027-efesmap.md) records efesmap and hybrid memory. Build the mapper before the broader audit. The main agent decides delegation.
- [ADR-0026](../architecture/adr/0026-evren-worker.md) records the opt-in EVREN worker, scoped approval, and the provider evidence required before live use.
- [ADR-0025](../architecture/adr/0025-project-skill-selection.md) keeps the optional shortlist in existing project context and gives Head Ants task-level selection through Smart Routing.
- [ADR-0023](../architecture/adr/0023-smart-office.md) replaces earlier stock effort and inline defaults with Smart Office Intake on every command and conditional Assembly, QA and Desk Ops. Keep high+ for complex documents and Terra first reads under Astra or Sol.

## Earlier decisions (subject to later ADRs)

- Require verified Terra for document intake before Astra or Sol takes over. Defer the first read if Terra is unavailable. [ADR-0022](../architecture/adr/0022-terra-document-intake.md)

- Require verified high reasoning or higher for every worker. Use lighter models only for bounded PDF work after checking a non-sensitive sample. Use inline fallback for unavailable settings or uncertain PDF work.
  [ADR-0021](../architecture/adr/0021-verified-pdf-routing.md)

- Make Head Ants coordinating up to 2 Ants EFES's unified main task solver (fixed owner-selected Head Ants model, Head Ants-owned worker selection, 5-stage wave loop with contract freeze, max 1 escalation, post-Ant scope audit, Reported-until-Verified, no shared board).
  [ADR-0020](../architecture/adr/0020-opt-in-ants-collaboration.md)

- Track installed EFES release/component hashes in `docs/efes/manifest.json` (`efes-release.json` upstream) with 7-state 3-way diffing, dry-run planning, declarative-only remote caching, and journaled rollback in `Apply-Efes.ps1`.
  [ADR-0019](../architecture/adr/0019-smart-version-control-and-self-update.md)

- Ship an optional native Founder skill gated by explicit `docs/memory/project.json` intent (`commercial_product` / `external_user_product`), lazy-loaded references, and strict Observed-vs-Simulated boundaries; keep disabled for EFES and unknown/personal projects.
  [ADR-0018](../architecture/adr/0018-founder-product-validation-skill.md)

- Route material design work through the Chief and applicable advisors. Clarity, accessibility, and professional finish determine design readiness.
  [ADR-0017](../architecture/adr/0017-design-advisor-routing.md)

- Use the newest eligible model generation for the assignment and at least high reasoning effort on every delegated role.
  [ADR-0015](../architecture/adr/0015-high-worker-effort.md)

- Ship an Impeccable-inspired Design Chief skill in the starter. Delegate it only when the client verifies a current worker at high effort or higher.
  [ADR-0014](../architecture/adr/0014-impeccable-design-chief.md)

- Keep the startup handoff focused on current context and progress. Read decisions and archived sessions when relevant.
  [ADR-0013](../architecture/adr/0013-short-startup-handoff.md)

- Start coding tasks with a bounded local `efesmap` query and fall back to direct search when unavailable. (Earlier discovery ADR retired in v2.0.0.)

- Verify a current worker model and effort for the actual assignment and client. Keep work inline when the required settings cannot be verified.
  [ADR-0011](../architecture/adr/0011-session-verified-routing.md)

- Apply Efes from the target assistant. Preserve existing project files and keep a Markdown handoff plus a local `efesmap` map with a pending fallback.
  [ADR-0010](../architecture/adr/0010-project-local-starter.md)

- Assess each scoped task before selecting a verified worker model/effort pair;
  roles define responsibility/access, explicit settings win, and delegation
  depends on useful independent ownership ->
  [ADR-0009](../architecture/adr/0009-adaptive-worker-routing.md)

- Hardened for sharing: permissive-use license clause (anyone with repo
  access may use/copy/modify for their own projects), removed the enforced
  general-manager model default in favor of a documented recommendation →
  [ADR-0008](../architecture/adr/0008-harden-for-sharing.md)
- Vendored a fixed 4-role agent delegation roster (explore/fast/hard/
  validate) for Claude Code + Codex CLI, specialized per project by the
  bootstrap interview; general manager = top-level session, no 5th
  orchestrator agent →
  [ADR-0007](../architecture/adr/0007-vendor-agent-role-pipeline.md)
- Established project identity as Efes with a proprietary license
  (owner: Efe) →
  [ADR-0006](../architecture/adr/0006-project-identity-and-license.md)
- Cursor entry file + skill pointer ship by default (like Claude Code); other
  tools stay on-demand → `CHANGELOG.md` v0.5.0
- Governance hardening: progress rotation, canonical session ritual, skeleton
  versioning (`CHANGELOG.md`), native per-tool skill wiring, bootstrap
  placeholder guard, post-bootstrap `EFES.md` removal →
  [ADR-0005](../architecture/adr/0005-governance-hardening.md)
- Vendored `ponytail` (minimal-code discipline) + `caveman` (terse chat output)
  as always-on built-in skills; context-compression proxies (Headroom) rejected →
  [ADR-0004](../architecture/adr/0004-vendor-ponytail-caveman-skills.md)
- Test-first discipline with a stack-appropriate runner; tests are first-class,
  not optional →
  [ADR-0003](../architecture/adr/0003-test-first-discipline.md)
- Two-lane workflow (strict vibe + spec) with shared invariants; full SDD/PR
  ceremony deferred to post-alpha/beta →
  [ADR-0002](../architecture/adr/0002-two-lane-workflow.md)
- Adopted an agent-first governance model →
  [ADR-0001](../architecture/adr/0001-adopt-agent-first-governance.md)
