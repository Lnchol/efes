# Routing subagent work (Head Ants & Ants)

[Smart Routing](../../skills/smart-routing/SKILL.md) defines EFES's main task solver: **Head Ants** (the single top-level session on the owner's fixed exact model) coordinates at most 2 **Ants** using live active-client controls ([ADR-0020](../architecture/adr/0020-opt-in-ants-collaboration.md)). Head Ants alone selects each Ant's model and effort from live client controls. Role files define access and ownership only.

## Examples

| Assignment | Decision |
| --- | --- |
| Rename a heading or tightly coupled edits | Keep the small or coupled change inline on Head Ants' fixed model. |
| Narrow independent read-only scan (file reading, fact extraction, chat summary, simple table/chart) | Head Ants dispatches up to 2 read-only `code-explorer` Ants on a verified fast/light tier at `low effort` (or `host-default (not exposed)` when the client has no effort knob); escalate at most once on uncertain or failing output. |
| Bounded independent implementation or standard verification | After contract freeze, dispatch `fast-task-executor` (exclusive file ownership) or `validation-runner` on the newest eligible general-purpose tier at `high` effort; run post-Ant scope audit before integrating. |
| Review a change that can lose project files | Use the newest eligible model in the most capable tier at `high` effort or higher, or keep inline on Head Ants. |
| Shape a substantial UI flow or independently review rendered screens | Apply [Design Chief](../../skills/design-chief/SKILL.md) inline in Head Ants by default, or attach it to a strong-tier Ant brief at `high` effort or higher (never lightweight read-only tier). |
| Diagnose unexplained concurrent corruption | Use the newest eligible model in the most capable tier at `xhigh` effort when supported. Keep dependent fixes with Head Ants. |
| Active client cannot verify an eligible worker model or required control | Work inline on Head Ants' fixed model and record the blocker in the inline status ledger. |

## Client checks (live host-control verification)

- **Codex:** inspect the running worker tool for allowed models and efforts. Existing role TOMLs carry no model or effort pins (`max_depth = 1`). Pass both selected model and effort explicitly. Use a scoped generic worker if a native role fixes incompatible settings.
- **Claude Code:** inspect the actual Agent tool and resolved model aliases. Claude model and effort precedence can affect the result. [Claude Code subagent documentation](https://code.claude.com/docs/en/sub-agents)
- **Antigravity:** inspect the active surface (`invoke_subagent` exposes model tier and workspace mode without a separate effort knob). Verify the model tier live, record effort as `host-default (not exposed)`, allow verified fast/light tiers for bounded read-only Ants, and prefer the strongest verified tier or inline Head Ants for complex or high-consequence work. [Antigravity subagent documentation](https://antigravity.google/docs/subagents)

A role name, launch success, or a model's self-report does not prove backend settings. Record the explicit request and any host confirmation in the inline status ledger. Efes is an instruction-based procedure and relies on the client to apply its controls.
