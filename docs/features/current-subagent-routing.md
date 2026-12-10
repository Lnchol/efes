# Current subagent routing

Efes helps the lead decide whether to delegate, choose a suitable worker, and verify its settings against the active client before dispatch. The same procedure ships in each starter project.

## Contract

- Assess outcome, complexity, uncertainty, consequence, and independent ownership before dispatch. Use the existing responsibility and access roles. Give each worker an acceptance check.
- Choose the newest eligible model generation in a tier suited to the assignment, using the active client and account's verified worker inventory. Resolve aliases when needed. Recheck the exact model, reasoning effort, role, and context controls before spawning, replacing, or resuming a worker. Avoid fixed model IDs in portable rules.
- Require high reasoning effort or higher for every delegated assignment, including read-only work. Use an unpinned route. Keep small, tightly coupled, and unverifiable assignments inline. Use a current general-purpose worker for other substantial non-PDF assignments. Use a specialist only for an explicitly authorized assignment.
- Extract text, render pages, or run OCR locally for PDFs. Delegate bounded PDF work only to a lighter model whose effective model, effort, and input support have been verified with a non-sensitive sample. Keep other PDFs, uncertain output, and failed checks inline. See the [routing skill](../../skills/smart-routing/SKILL.md#3-live-host-control-verification-and-unified-tiering).
- New project rules require the routing skill before delegation and the wrap skill at handoff. Existing project-owned rules, notes, and skill versions keep precedence. The installer adds missing copies to both native layouts.

## Acceptance

A fresh setup installs the same routing and handoff bundles in both layouts and its project rules reference them. Reapplying setup updates recognized stock routing and preserves custom routing and project rules. The live PDF check records the effective model and effort from host session metadata and confirms the required input using the sample. If the client cannot verify an eligible route, the lead works inline.
