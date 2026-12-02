# Impeccable Design Chief

For the companion advisors and routing rules, see [Design Chief and advisor routing](./design-advisor-routing.md).

## Outcome

Use the Design Chief for substantial interface decisions and independent design reviews in projects that use Efes. The lead can also apply the same workflow inline for focused work or when the client cannot verify a suitable worker.

## Scope

- Use Impeccable's shape, critique, audit, and polish guidance for product design. Preserve project requirements, existing design decisions, and platform conventions.
- Ship an Efes-owned Markdown skill through the existing installer for Codex, Antigravity, and Claude Code. The skill runs with the project's available inspection and verification tools. Upstream installation, hooks, live mode, and detector are outside this integration.
- Make the specialty available through Smart Routing. For a delegated assignment, verify the current model, explicit high or higher effort, context, and tools in the active client. Keep shared ownership and final decisions with the lead.

## Flow

1. Identify the user, task, surface, design system, and interaction to design or review. Use existing product and design documentation where available.
2. Select the workflow that fits the request. Shape a new flow, critique usability, audit implementation quality, or polish an accepted direction.
3. Give any worker a bounded surface, relevant paths, observed behavior, constraints, and expected evidence. A review is read-only. Route approved implementation separately with scoped ownership.
4. Report prioritized findings or a decision, concrete acceptance checks, and any verification still needed. The lead integrates the result and follows the project workflow.

## Acceptance criteria

- Fresh setup installs matching `design-chief` and `smart-routing` skills in both native skill layouts and can be repeated without changes.
- Reapplying setup updates known Efes Smart Routing versions, adds the missing Design Chief skill, and preserves customized copies of either skill.
- Smart Routing identifies the Design Chief route, verifies at least high effort for delegated design work, and uses the inline workflow when no eligible dispatch exists.
- The Design Chief can apply the core design and review workflows locally without executing upstream software.
