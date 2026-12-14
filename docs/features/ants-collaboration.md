# Ants collaboration

**Head Ants** coordinates workers through [Smart Routing](../../skills/smart-routing/SKILL.md) and its [Office route table](../../skills/smart-routing/office-routes.json). The owner selects the exact lead model. Head Ants keeps that model and selects worker settings from the active client. Each Office stage picks the access it needs from the existing unpinned roles (`code-explorer`, `fast-task-executor`, `hard-task-specialist`, and `validation-runner`). [ADR-0023](../architecture/adr/0023-smart-office.md) updates the earlier Ants and document-intake decisions.

## Work in order

1. **Intake.** Start each project command with a tiny read-only attempt. Use the cheapest verified fast route for routine reads, with Terra preferred when eligible. Verify input support using a harmless sample in the intended format. For all task documents with Astra or Sol leading, require Terra at high reasoning or above. Complex documents require high reasoning or above and verified deep reading across leads. Return cited facts, scope gaps, and uncertainty. Ask once for missing evidence, then defer the affected reading if it remains unresolved.
2. **Freeze and build.** Head Ants verifies decisive references and freezes interfaces and exclusive paths before assigning writes. Small or coupled implementation can stay inline after Intake. Substantial independent work can use a verified worker at high reasoning or above. Audit owned paths after each write handoff and require exact commands, exit codes, and pass or fail evidence for reported checks.
3. **Assembly.** Optional Sol Assembly combines accepted outputs after the freeze. Capture the baseline and give Assembly only the material it needs and its exclusive paths. Head Ants checks the resulting scope and integrates.
4. **QA.** Verified Astra reviews only this run's diff hunks and minimal test evidence. Record severity and location for each finding. Keep pre-existing changes outside the QA brief, even in a file this run touched.
5. **Desk Ops.** Use the cheapest verified fast route for status. For an explicitly authorized exact Git action, Head Ants first verifies tests, diff, remote, and branch. A push requires scoped permission and unchanged approved state. Use the same authorized command and destination. Treat a denial as blocked. No force or escalation.

Keep at most two workers active and avoid nested dispatch. Apply project and host controls before dispatch, replacement, or resume. An eligible specialist needs an explicitly authorized assignment. Allow at most one in-scope escalation per subtask outside Desk Ops. Document Intake uses the targeted follow-up above. Record `BLOCKED` or `UNVERIFIED` where applicable, continue independent work, and keep the provider fixed.

## Narrow handoffs

- **Quick lookup.** “Find the declaration of `Update-EfesSkill` in `scripts/Apply-Efes.ps1`. Return one verified file and line.” Supply the read-only role, verified model and effort, and acceptance check.
- **Document.** “Locate the panel width in Table B. Return the value, unit, file and page, and any unreadable labels.” Complete the same-format sample check before sharing the document.
- **Dirty checkout.** Record the pre-task baseline. Give QA only the hunk this run changed and the relevant test result. Ask for severity, path and line, and the supporting evidence for each finding.

Track the stage, role, owned scope, verified model and effort, acceptance check, status, and blocker in the lead's turn. When pausing, reuse the existing `wrap-session` checkpoint.

## Advisor and v1 scope

Design Chief, Frontend Design, Remotion, Web App Testing, and eligible Founder advice keep their existing routes and inline defaults. Use an eligible worker only when a distinct assignment warrants it. The [v1 acceptance gates](efes-v1-release-candidate.md), schema-1 manifests, zero token telemetry, and the 1,700-byte ceiling for generated `codex-v1` instructions still apply.
