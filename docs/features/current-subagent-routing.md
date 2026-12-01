# Current subagent routing

Efes helps the lead decide whether to delegate, choose a suitable worker, and verify its settings against the active client before dispatch. The same procedure ships in each starter project.

## Contract

- Assess outcome, complexity, uncertainty, consequence, and independent ownership before dispatch. Use the existing responsibility and access roles. Give each worker an acceptance check.
- Choose the newest eligible model generation in a tier suited to the assignment, using the active client and account's verified worker inventory. Resolve aliases when needed. Recheck the exact model, reasoning effort, role, and context controls before spawning, replacing, or resuming a worker. Avoid fixed model IDs in portable rules.
- Require high reasoning effort or higher for every delegated assignment. Use the general-purpose tier for bounded work and the most capable current tier for deep, uncertain, or consequential work. Handle small or tightly coupled tasks inline. If the client cannot verify and explicitly apply the settings, continue inline.
- New project rules require the routing skill before delegation and the wrap skill at handoff. Existing project-owned rules, notes, and skill versions keep precedence. The installer adds missing copies to both native layouts.

## Acceptance

A fresh setup installs the same routing and handoff bundles in both layouts and its project rules reference them. Reapplying setup updates recognized Efes routing skills and preserves custom routing and project rules. The policy requires a verified current model and high reasoning or higher for every delegated role. A live dispatch records the exact model and effort passed to the host. If no eligible worker can be verified, the lead works inline.
