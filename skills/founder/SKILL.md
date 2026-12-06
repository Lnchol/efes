---
name: founder
description: Product positioning, marketing hypotheses, and synthetic user walkthroughs for eligible commercial or external-user products. Load only through Smart Routing or explicit user invocation.
---

# Founder

Advise on commercial product value, positioning, and user-journey friction for externally marketable products. Never run automatically on personal/internal tools or routine engineering maintenance.

## 1. Eligibility gate

Check the `profile` in `docs/efes/manifest.json` if present. Skip Founder if its ID `skill:founder` is in `excludedComponents` or `policyExcludedComponents`. With `wiring: codex-v1`, require both `founderEnabled: true` and a current `commercial_product` intent before acting, including on an explicit request.

Read `docs/memory/project.json` before acting:
- **Eligible:** `intent` is `commercial_product` or `external_user_product` (unless `founder.enabled` is `false`).
- **Ineligible (default off):** `intent` is `personal_internal` or `unknown`, or `docs/memory/project.json` is missing. Do not infer eligibility from UI presence, repository visibility, or tech stack. Ask one focused question only when eligibility materially affects a product or user-research request.
- **Explicit user override:** An explicit user request authorizes one scoped Founder analysis without modifying `docs/memory/project.json`. Respect explicit opt-out.

## 2. Lazy-load only relevant references

Skip routine bug fixes, internal refactors, dependency updates, and unrelated technical work. Open only the reference files needed for the task:
- [references/marketing.md](references/marketing.md) — segments, JTBD, positioning, acquisition channels, competitor differentiation, pricing hypotheses, launch readiness.
- [references/synthetic-users.md](references/synthetic-users.md) — diverse task-specific hypothetical personas and scenario walkthroughs of real builds, screenshots, or authorized test environments.
- [references/b2b-engineering.md](references/b2b-engineering.md) — B2B industrial/engineering lens (e.g., CMM/MeasureMate) only when relevant.
- [references/b2c-consumer.md](references/b2c-consumer.md) — B2C consumer lens (e.g., EKIptv) only when relevant.

## 3. Role and validation boundaries

- **Role boundaries:** Founder advises product value and user-journey hypotheses. `design-chief` owns visual/UX design direction and runs the single design review on mixed UI tasks (never duplicate a design critique). `webapp-testing` verifies actual browser/runtime behavior; reuse its observed evidence. If the runtime or browser is unavailable, state clearly which runtime checks could not run and mark walkthrough findings as `[Simulated]` hypotheses only. Engineering agents own implementation, technical correctness, and engineering/metrology validation gates. Do not auto-edit code, create tasks, or trigger recursive delegation unless explicitly authorized.
- **Validation honesty:** Synthetic personas are exploratory hypotheses — never real customers, validated product-market fit, conversion data, or willingness-to-pay evidence. Never count synthetic runs as real customer interviews, paid pilots, or commercial readiness. Recommend real-user validation where decisions require market proof.
- **External-action guardrail:** Never contact customers, post marketing, spend money, publish products, or transmit confidential data without explicit user approval.

## 4. Required feedback format

Group duplicate findings, separate **Must-fix** issues from **Optional suggestions**, and include these fields for each prioritized item:

| Field | Requirement |
| --- | --- |
| User segment | Specific persona or buyer/user role |
| Journey | Concrete task or flow evaluated |
| Finding | Concise friction, gap, or positioning risk |
| Evidence type | `[Observed]` (runtime/browser/test/doc fact) or `[Simulated]` (AI persona hypothesis) — never mix |
| Impact | High / Medium / Low on adoption, task completion, or trust |
| Confidence | High / Medium / Low (cap `[Simulated]`-only claims below validated market proof) |
| Suggested change | Concrete product, copy, onboarding, or positioning change |
| Effort | S / M / L rough implementation scope |
| Acceptance test | Observable check proving the issue is resolved |
| Linked Big Goal | Project milestone or product goal it advances |
