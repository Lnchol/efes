---
name: smart-routing
description: Route material UI changes, standalone design review, programmatic video, browser QA, and eligible Founder product/user reviews using scoped skills. Before assigning, replacing, or resuming a worker, verify a current model and reasoning effort.
---

# Smart routing

When selecting advisors, read only the `profile` of `docs/efes/manifest.json` if present. Skip a role whose `skill:<role>` ID is in `excludedComponents` or `policyExcludedComponents`, including cached or global copies. Report selected roles that are unavailable.

## Design and validation

Use this section for substantial UI work, explicit design review, a video deliverable, or browser-based QA. Small styling changes, ordinary CSS animations, backend work, and unrelated tasks continue directly or through the normal delegation route. An explicit browser QA deliverable still applies to a small change.

Open [design-routes.json](design-routes.json) first. Match each role when every fact in any of its clauses is true. Treat absent facts as false. List the selected roles before starting, then open each selected SKILL.md at the start of its phase. Record any selected entry that is unavailable.

- **materialUi** asks to create or materially change an interface, primary interaction flow, or visual system. Adding a major user-facing control and its states can qualify even in one file. **materialReview** asks for a substantial design review or a UI bug that requires a material design decision.
- **video** calls for a programmatic video, composition, or motion graphic. **brandDirection** means the video needs a visual direction decision.
- **browserQa** calls for web interaction testing or a browser bug reproduction. **runnableWebUi** means a supported web target can be exercised. Recheck availability after implementation.

Use the bundled role paths from the active native skill layout. Reuse an already available upstream skill only when its reviewed revision and compatibility can be confirmed. When multiple copies are discoverable, bind the chosen path once. Preserve project-defined guidance. If a selected role cannot be trusted or loaded, finish feasible work with project tools and record the missing guidance or evidence.

- The [Design Chief](../design-chief/SKILL.md) owns design direction and review. For a material UI change or open video direction, share one brief with enough detail to align the work. Pass requirements, accessibility checks, paths, and available evidence to the relevant advisors.
- [Frontend Design](../frontend-design/SKILL.md) guides implementation. [Remotion](../remotion-best-practices/SKILL.md) owns the video guidance. Read the upstream guidance needed to meet the brief and resolve material design questions.
- [Web App Testing](../webapp-testing/SKILL.md) verifies a runnable web target. Reuse its reproduction steps, screenshots, and assertions in the Chief's review. If the browser or target is unavailable, state which checks remain unverified.

Apply these roles inline by default. Prioritize clarity, accessibility, and professional finish against the agreed brief. Use product requirements and accessibility to resolve stylistic trade-offs. Judge hierarchy, copy, consistency, and important interaction states on the rendered surface when available. Resolve material issues and recheck the affected states until the work meets the agreed quality bar or a concrete blocker remains.

If distinct ownership or a fresh review materially helps, the lead may delegate through the existing access roles and verified model controls below. Workers receive their phase, brief, and evidence and do not delegate further.

## Product and Founder advisory

Use [founder-routes.json](founder-routes.json) only for product strategy, feature prioritization, customer experience, onboarding, pricing hypotheses, positioning, launch readiness, market research, or product milestone/feedback review. Routine bug fixes, internal refactors, dependency updates, and unrelated technical work skip this route completely.

- Read `docs/memory/project.json` to determine `eligibleProject`: true only when `intent` is `commercial_product` or `external_user_product` and `founder.enabled` is not `false`. Default off for `personal_internal`, `unknown`, or a missing file. Never infer eligibility from a UI, repository visibility, or stack. Ask only when eligibility materially affects the task.
- For a manifest profile with `wiring: codex-v1`, use Founder only when the project intent is `commercial_product` and the manifest's `founderEnabled` is `true`. A one-off request must still pass this profile gate.
- An explicit user request sets `explicitOptIn` for one scoped analysis without changing `docs/memory/project.json`. Respect explicit opt-out (`explicitOptOut` or `founder.enabled: false`).
- When selected, open [Founder](../founder/SKILL.md) and lazy-load only the matching `skills/founder/references/*.md` modules from `founder-routes.json`.
- On mixed UI and product tasks, `founder` advises product value and user-journey hypotheses, `design-chief` owns design direction and the single visual/UX design review, `webapp-testing` owns observed browser/runtime verification (or records runtime unavailability), and engineering agents own code and validation gates. Do not duplicate design reviews, auto-edit code, or recurse delegation.

## Delegation

1. **Scope the assignment.** Identify the outcome, constraints, uncertainty, consequences, and acceptance check. Reuse the task's initial Graphify discovery and verify relevant paths and symbols in source. Follow the project startup rule if discovery is still pending. Use the main session for small or tightly coupled work. Delegate a substantial independent assignment with an owner and a clear result.
2. **Choose the role.** Use an explorer for read-only facts, a fast executor for bounded edits, a specialist for unresolved architecture or diagnosis, and a validator for independent checks. Give write workers exclusive file ownership. Use a generic worker with the same brief when it offers better control over settings.
3. **Check the active worker inventory.** Before every spawn, replacement, or resume, verify current, non-legacy model IDs or resolved aliases, supported efforts, availability, and any required context or tool access for this account and client. Use the live dispatch schema and provider inventory. Treat saved settings, old sessions, and names from examples as hints. A deprecated, superseded, unresolved, or unverified choice is ineligible.
4. **Choose verified settings.** Select the newest eligible model generation in the appropriate tier. Every delegated assignment requires at least high reasoning effort. Use the user's explicit settings when they meet the same requirements. If they cannot be honored, explain which setting is blocked and continue inline where feasible.

| Assignment | Default choice |
| --- | --- |
| Small or tightly coupled work | Keep it in the main session |
| Bounded independent implementation, research, or review | Newest eligible general-purpose model, high effort |
| Design Chief assignment | Use the same model tiers and high-effort minimum as other assignments |
| Deep work, consequential changes, or substantial uncertainty | Newest eligible model in the most capable tier, high effort. Use xhigh when both uncertainty and consequence are high and the client supports it. |

Verify the exact role and context mode accept both settings together. If overrides require a worker without inherited history, give it a self-contained brief and retain the required access limits. Pass the model and effort explicitly. If a verified current choice or the required controls are unavailable, continue in the main session. Never let a native role, inherited defaults, or a resumed legacy worker silently select the settings.

For Design Chief work, include the design workflow in the brief when the worker cannot load the local skill. Use the skill inline for focused work or when no eligible worker is available.

Brief each worker with its task, owned paths, relevant evidence, constraints, and acceptance check. Include the file and symbol references it needs so it can reuse discovery without re-reading graph output. Tell write workers to preserve other edits. Record the role, selected model and effort, and any fallback. Report host-confirmed settings when available. Reassess when scope or evidence changes and hand off remaining work only if delegation still helps.
