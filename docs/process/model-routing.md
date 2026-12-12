# Routing subagent work (Head Ants & Ants)

[Smart Routing](../../skills/smart-routing/SKILL.md) defines EFES's main task solver: **Head Ants** (the single top-level session on the owner's fixed exact model) coordinates at most 2 **Ants** using live active-client controls ([ADR-0020](../architecture/adr/0020-opt-in-ants-collaboration.md)). Head Ants alone selects each Ant's model and effort from live client controls. Role files define access and ownership only.

## Terra document handoff

When Astra or Sol leads, apply [document intake](../../skills/smart-routing/SKILL.md#document-intake-before-triage) before the examples below. Give verified Terra the question and relevant files. Terra reads at high reasoning, then sends a short, cited brief back to the selected lead. The lead handles analysis and delivery. Keep unresolved reading with Terra even if an inline route would otherwise apply.

For example, Terra might report that Table B on page 2 gives panel widths of 9 mm and 12 mm while the third entry is illegible. The lead can compare the two known measurements and ask Terra to recheck the missing value before computing a three-panel mean.

## Examples

| Assignment | Decision |
| --- | --- |
| Rename a heading or tightly coupled edits | Keep the small or coupled change inline on Head Ants' fixed model. |
| Substantial independent read-only scan | Use a current general-purpose `code-explorer` at high reasoning or higher when the route can be verified. Keep small scans inline. |
| Map PDF pages or select a figure with Astra or Sol | Verify Terra using a harmless sample in the same format. Have Terra extract text or render pages and cite the results. Defer the reading if verification fails. |
| Bounded independent implementation or standard verification | After contract freeze, dispatch `fast-task-executor` (exclusive file ownership) or `validation-runner` on the newest eligible general-purpose tier at `high` effort; run post-Ant scope audit before integrating. |
| Review a change that can lose project files | Lead inline. Use a verified specialist at high reasoning or higher only with explicit authorization for that assignment. |
| Shape a substantial UI flow or independently review rendered screens | Apply [Design Chief](../../skills/design-chief/SKILL.md) inline by default. When authorizing a worker, use the same verified non-PDF routing rules. |
| Active client cannot verify an eligible worker model or required control | Record the blocker. Defer required Terra reading and continue independent work inline. |

## Client checks (live host-control verification)

- **Codex:** inspect the running worker tool for allowed models and efforts. Use an unpinned role that accepts both settings explicitly. Check worker turn metadata for the resolved model and effort.
- **Claude Code:** inspect the active agent tool, resolved model aliases, and effort precedence. Stay inline if the required settings cannot be verified. [Claude Code subagent documentation](https://code.claude.com/docs/en/sub-agents)
- **Antigravity:** inspect the active agent tool. Without effort controls, defer mandatory Terra intake and work inline on other tasks. [Antigravity subagent documentation](https://antigravity.google/docs/subagents)

Use host metadata to verify effective settings. Record those settings and any fallback in the status ledger. Efes relies on the client to apply its dispatch controls.
