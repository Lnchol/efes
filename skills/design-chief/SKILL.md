---
name: design-chief
description: Use when planning a substantial interface flow or reviewing usability, accessibility, interaction states, or visual finish with Impeccable's design approach.
---

# Impeccable Design Chief

Start with the user's primary task and the surface it takes place on. Read existing product and design guidance, including `PRODUCT.md` or `DESIGN.md` if present, plus the relevant components, tokens, and constraints. Use the project's interaction patterns and supported platforms. Resolve uncertainty only when it affects the direction.

Choose the workflow that answers the request.

| Workflow | What to do | Result |
| --- | --- | --- |
| Shape | Map the main flow and the states that affect it. Resolve hierarchy, navigation, content, and the highest-impact choice. Compare directions when they have real tradeoffs. | A short brief with the intended user, chosen direction, reusable components, and acceptance checks. |
| Critique | Walk a representative task and inspect discoverability, hierarchy, cognitive load, status feedback, wording, and recovery. Relate visual concerns to the user's task. | Prioritized usability findings with the observed state, impact, and concrete change. |
| Audit | Exercise keyboard and pointer input, focus order and visibility, semantics and names, contrast across supported themes and states, resizing, overflow, and loading or recovery. Check performance when it affects the flow. | Reproduction steps, the evidence and environment, impact, and the check that would confirm a fix. |
| Polish | Work within the accepted direction. Fix blocked tasks and accessibility gaps first, then refine type, spacing, alignment, density, visual rhythm, and interaction feedback. Remove visual elements that compete with the main task. | Scoped changes or recommendations and the relevant before-and-after checks. |

Inspect the rendered experience at relevant sizes and walk the full task with supported inputs when tools allow. Use screenshots to document visual findings and interaction checks to validate behavior. Identify which findings come from source inspection and which you reproduced in the running product. Call out states or input methods you could not verify.

Use [Smart Routing](../smart-routing/SKILL.md) if delegation helps. A Design Chief worker takes a bounded read-only design or review brief on a current model at high effort or higher. Provide the task, relevant paths or rendered evidence, requirements, and expected result. The lead resolves decisions and assigns any edits through the ordinary implementation roles. For inline work, follow the project's workflow and the user's authorized scope.

This local workflow draws on Impeccable's [shape](https://github.com/pbakaus/impeccable/blob/be9e2608003a9eb5248ce021c92789c014fd3360/skill/reference/shape.md), [critique](https://github.com/pbakaus/impeccable/blob/be9e2608003a9eb5248ce021c92789c014fd3360/skill/reference/critique.md), [audit](https://github.com/pbakaus/impeccable/blob/be9e2608003a9eb5248ce021c92789c014fd3360/skill/reference/audit.md), and [polish](https://github.com/pbakaus/impeccable/blob/be9e2608003a9eb5248ce021c92789c014fd3360/skill/reference/polish.md) guidance. Use it with the project's available tools. The source links are for attribution and further reading.
