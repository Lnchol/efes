# Current subagent routing

The starter ships [Smart Routing](../../skills/smart-routing/SKILL.md) with its [Office route table](../../skills/smart-routing/office-routes.json) in each native skill layout. [Smart Office](smart-office.md) defines the feature and [ADR-0023](../architecture/adr/0023-smart-office.md) records the current decision.

## Contract

- Start every project command with tiny, read-only Intake. Use the cheapest verified fast route for routine reads, with Terra preferred when eligible. Verify input support using a harmless sample in the intended format. For task documents with Astra or Sol leading, verify Terra at high reasoning or above. Complex documents require high reasoning or above and verified deep reading across leads. If required document intake fails, defer the affected reading.
- Head Ants keeps the exact owner-selected lead model. Check the active client's resolved model, effort, input, context, and permissions before dispatch, replacement, or resume. Observe stricter project and host controls. Use the existing unpinned roles, the newest eligible generation for the assignment, and high reasoning or above for substantial or complex implementation.
- When needed, Sol Assembly combines accepted outputs after the contract and exclusive paths are fixed. Astra QA reviews only this run's diff hunks and minimal test evidence, returning findings with severity and location.
- Desk Ops uses the cheapest verified fast route for status. Exact Git actions require explicit authorization and lead verification of tests, diff, remote, and branch. A push requires scoped permission and unchanged approved state. No force or escalation.
- Keep stages in order, at most two workers active, and no nested delegation or provider fallback. Report `BLOCKED` or `UNVERIFIED` where applicable. Keep work inline where the policy allows it. Existing design, video, browser QA, and Founder eligibility still apply.

## Acceptance

- A fresh setup installs both native copies of the routing and handoff bundles. Project rules reference the routing skill and use the wrap skill at handoff.
- Reapplying setup updates recognized stock routing and preserves custom routing and project rules. Keep the existing schema-1 and [v1 acceptance gates](efes-v1-release-candidate.md).
- Validate quick reads, unavailable controls, failed format samples, dirty baselines, output-only review, and denied push in policy fixtures. Record live client checks separately using host metadata and actual command results. Report capability or readiness as `UNVERIFIED` when only a fixture or plan is available.
