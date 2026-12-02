# Automation — make the gate enforce itself

The Definition of Done is only real if something checks it. Wire these as the
stack solidifies (Phase 1+), so the gate doesn't depend on anyone remembering.

## CI

Efes runs the PowerShell starter tests on Windows for pull requests, pushes to main, and manual dispatches. Run `./tests/Test-Efes.ps1` locally. Add `-WithGraphify` when the installed CLI is available. For routine EFES-repo development, follow [efes-dev-policy.md](./efes-dev-policy.md) to run focused `-Scope` checks instead of redundant full-matrix reruns; CI keeps the full dual-shell gate and downstream projects retain their own testing and CI configuration.


## Local / pre-commit (optional)

A git pre-commit (or pre-push) hook can run lint + format + tests before code
leaves the machine — the same checks as CI, earlier. Use the stack's idiom
(e.g. husky + lint-staged + commitlint for JS/TS, `pre-commit` for Python).
Keep hooks fast; push the slow checks to CI.

## Cost hygiene (agent sessions)

- **Model routing:** assess actual scope, uncertainty and consequence before
  selecting a verified model/effort pair (`AGENTS.md` §10 and
  `model-routing.md`). The workflow lane does not determine the settings.
- **Fan out useful independent work** with clear ownership; keep trivial or
  coupled tasks in the main chat. A code-navigation MCP (e.g.
  Serena) reads at symbol level — prefer it over whole-file reads once the
  codebase grows.
- **Prompt-cache stability:** see `ai-session-protocol.md` — keep `AGENTS.md`
  churn-free; session state belongs in the memory bank.

## Maturity gates

- **Pre-alpha:** vibe lane is the default; CI may be a thin smoke check.
- **Alpha/beta and after:** spec lane + **PR review** become the default; CI is a
  required, blocking gate on the default branch.

> Automation enforces the invariants from `workflow.md`; it never replaces the
> end-of-session memory update (`skills/wrap-session`).
