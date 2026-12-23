# Install EFES with an agent

Open the **target project** in your coding assistant. Use a separate, reviewed checkout of EFES. If you need one, follow [Get the starter once](./README.md#1-get-the-starter-once).

## Copy this prompt

Replace the goal and adjust the starter path if needed.

```text
Set up EFES in the project I have open. My reviewed EFES checkout is
$HOME/efes-starter. My goal is to build a notes app that works offline.

Read the target's existing instructions and inspect its Git status if applicable.
Follow EFES.md in the starter. Preview the changes first. Preserve my rules,
skills and uncommitted work. Apply compatible changes, verify the installation,
then summarize what changed and flag anything that needs my decision.
Do not commit, push or publish.
```

## Instructions for the agent

1. Resolve the starter and project to separate directories. Confirm the target is the intended project root. If the goal is missing, ask for it.
2. Follow the [preview and apply commands](./README.md#3-preview-the-changes) with the actual paths and literal goal. Inspect `UpdatePlan.Items` and `Conflicts`. Stop on an error or incompatible plan.
3. Preserve custom instructions. Only use `-AdoptRules` for explicitly requested, compatible changes after reviewing the affected files. See [existing projects](./HOW-TO-USE.md#existing-projects).
4. Check the result, inspect the manifest and review changed files, including untracked files. Report preserved conflicts separately. Installation alone cannot confirm which skills the running client discovered.
5. Keep existing project context. Use [project skill selection](./skills/smart-routing/SKILL.md#project-skill-selection) for an optional shortlist. Suggest a fresh session if the client cached old rules.

The [optional code index](./HOW-TO-USE.md#optional-code-index) can be installed later. Use direct source search when it is unavailable.
