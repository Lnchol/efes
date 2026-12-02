# Synthetic user research module

Load this file only for synthetic user walkthroughs, onboarding/UX friction discovery, or product milestone feedback reviews on an eligible product.

## Persona design

- Generate 2–4 diverse, task-specific hypothetical personas grounded in explicit product context (and sourced domain evidence where available).
- Avoid generic stereotypes; define each persona's goal, technical comfort, environment constraints, and abandonment trigger.

## Scenario walkthrough

1. Inspect actual available artifacts first: runnable build, authorized test environment, screenshots, UI copy, docs, or `webapp-testing` outputs.
2. Walk each persona through the concrete user journey step by step.
3. Record observed friction, task failures, simulated reactions, severity (`Must-fix` vs `Optional`), evidence, and actionable improvement hypotheses.
4. Deduplicate overlapping findings across personas and note which segments hit each issue.

## Evidence separation and unavailable runtime

- Tag every claim explicitly as **`[Observed]`** (directly seen in a runnable build, browser trace, screenshot, test result, or source file) or **`[Simulated]`** (AI-generated persona reaction or hypothesis).
- If no runnable target, browser, or screenshot is available, state explicitly that runtime verification was unavailable, run a static artifact walkthrough only, and mark all behavioral reactions as `[Simulated]`.
- Never present synthetic walkthroughs as real user testing, validated product-market fit, or conversion proof. Recommend real-user validation where decisions carry commercial risk.
