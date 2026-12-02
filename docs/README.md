# Documentation map

Who writes what:

- **Humans** author `product/`, `architecture/` (incl. ADRs), `design/`,
  `process/`.
- **Agents** write `memory/` every session, and add ADRs + feature specs as work
  demands.

| Path                     | Purpose                                          |
| ------------------------ | ------------------------------------------------ |
| `product/vision.md`      | Why it exists, who it serves, differentiation.   |
| `product/roadmap.md`     | Living, phase-based plan.                         |
| `architecture/overview.md` | System architecture + diagram.                 |
| `architecture/repo-map.md` | Entry points, boundaries, exclusions, and map maintenance. |
| `architecture/stack.md`  | Locked tech stack + versions.                    |
| `architecture/adr/`      | One Architecture Decision Record per decision.   |
| `design/`                | Design system (only if there is a UI).           |
| `process/workflow.md`    | The two lanes (vibe / spec) + shared invariants. |
| `process/conventions.md` | Naming / API shape / logging / errors / commits. |
| `process/security.md`    | Secrets, authz, input, dependencies, disclosure. |
| `process/definition-of-done.md` | Quality gates.                            |
| `process/automation.md`  | CI + hooks that enforce the gate.                |
| `process/ai-session-protocol.md` | Start/end-of-session ritual.             |
| `process/model-routing.md` | Applying task-assessed model/effort and delegation policy. |
| `process/efes-dev-policy.md` | EFES-only research-first development and evaluation budget (not exported downstream). |
| `features/design-advisor-routing.md` | Design routing, source provenance, and evaluation. |
| `features/founder-skill.md` | Founder eligibility, routing, guardrails, worked samples, and context overhead. |
| `features/incremental-indexing.md` | Content-hash incremental indexing, invalidation policy, atomic updates, and rebuild command. |
| `features/self-update.md` | Smart version control, upstream resolution, 3-way manifest diff, dry-run, and transactional rollback. |
| `features/graphify-gemini-integration.md` | Secure DPAPI Gemini credential setup, per-project consent, secret screening, and AST-first semantic fallback. |
| `features/_template.md`  | Spec-before-code template.                       |
| `memory/`                | Living state: progress · context · decisions.    |
| `../skills/`             | Portable, tool-agnostic `SKILL.md` capabilities. |
