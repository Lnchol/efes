# Routing subagent work

The owner chooses the exact model for **Head Ants**, the top-level session. Head Ants keeps that model, chooses worker settings from the active client, checks the evidence, and owns decisions and approvals. Use [Smart Routing](../../skills/smart-routing/SKILL.md) and its [Office route table](../../skills/smart-routing/office-routes.json) for each project command. [ADR-0023](../architecture/adr/0023-smart-office.md) records the current decision.

## Route by assignment

| Assignment | Route |
| --- | --- |
| Locate the rule for a quick heading rename | Start with tiny, read-only Intake. Use the cheapest verified fast route with Terra preferred when eligible. Verify input support with a harmless sample, then ask for the file and line. Head Ants can make the coupled edit inline. |
| Find a measurement in a task document with Astra or Sol leading | Verify Terra at high reasoning or above and prove input support with a harmless sample in the intended format. Intake returns the value, unit, source location, and any uncertainty. The same effort and sample checks apply to complex documents across leads. Defer the affected reading if the required route fails. |
| Implement a bounded independent change | Freeze the contract and assign exclusive paths before using a verified build worker at high reasoning or above. Audit those paths before integration. |
| Combine a confirmed spec and two accepted worker outputs | Use optional Sol Assembly after contract freeze when it adds value. Give it only the accepted material and its exclusive paths. |
| Review changes in a dirty checkout | Use Astra QA when verified. Supply only this run's diff hunks and minimal test evidence. Ask for findings with severity and location. Head Ants verifies findings and owns integration. |
| Prepare a requested Git handoff | Use the cheapest verified fast worker for Desk Ops status. An exact Git action requires explicit authorization and Head Ants' verification of tests, diff, remote, and branch. For a push, require scoped permission and confirm the approved state is unchanged. No force or escalation. |
| Shape a substantial UI flow or review rendered screens | Apply [Design Chief](../../skills/design-chief/SKILL.md) and the existing design and browser routes. Use advisors inline by default. |

Intake comes first. Assembly, QA, and Desk Ops follow in that order where applicable. Keep at most two workers active and prohibit nested delegation. Report blocked work as `BLOCKED` and unverified evidence as `UNVERIFIED`. Continue authorized independent work without substituting providers or bypassing required reads.

## Verify the active client

- **Codex** exposes worker model and reasoning controls where supported. Use an unpinned role that accepts both settings and check the resolved worker turn metadata.
- **Claude Code** requires checking the live agent tool, resolved aliases, and effort precedence. [Claude Code subagents](https://code.claude.com/docs/en/sub-agents)
- **Antigravity** requires checking the live agent tool for model, effort, and permissions. [Antigravity subagents](https://antigravity.google/docs/subagents)

Before dispatch, replacement, or resume, verify effective model and effort, input and context support, and the required permissions. Choose the newest eligible generation for the route within project and host controls. Use the [collaboration guide](../features/ants-collaboration.md) for handoff and evidence examples.
