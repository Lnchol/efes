# Routing subagent work

[Smart Routing](../../skills/smart-routing/SKILL.md) defines the decision and eligibility checks. Verify the newest eligible model generation in the appropriate tier and at least high reasoning effort for every worker. Check the controls for the exact call. Role files define access and ownership.

## Examples

| Assignment | Decision |
| --- | --- |
| Rename a heading | Keep the small change in the main session. |
| Compare two primary-source standards | Use the newest eligible general-purpose model at high effort for substantial independent research. |
| Review a change that can lose project files | Use the newest eligible model in the most capable tier at high effort or higher. |
| Shape a substantial UI flow or independently review rendered screens | Use the [Design Chief](../../skills/design-chief/SKILL.md) specialty with a current verified model at high effort or higher, or apply the skill inline. |
| Diagnose unexplained concurrent corruption | Use the newest eligible model in the most capable tier at xhigh effort when supported. Keep dependent fixes with the owner. |
| Current model, role controls, or high effort cannot be verified | Work inline and say which setting could not be verified. |

## Client checks

- **Codex:** inspect the running worker tool for allowed models and efforts. Existing role TOMLs carry no model or effort pins. Pass the selected settings explicitly. Use a scoped generic worker if a native role fixes incompatible settings.
- **Claude Code:** inspect the actual Agent tool and resolved model aliases. Claude model and effort precedence can affect the result. [Claude Code subagent documentation](https://code.claude.com/docs/en/sub-agents)
- **Antigravity:** check the active surface and installed version. A documented tier in an agent file alone does not verify the model and effort for a given invocation. Continue inline when the client cannot verify the selected settings. [Antigravity subagent documentation](https://antigravity.google/docs/subagents)

A role name, launch success, or a model's self-report does not prove backend settings. Record the explicit request and any confirmation the host supplies. Efes is an instruction-based procedure and relies on the client to apply its controls.
