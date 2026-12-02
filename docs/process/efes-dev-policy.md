# EFES-Only Research-First Development & Evaluation Budget

> **Scope guard:** This policy applies **only** when developing or maintaining the EFES repository itself (bootstrap, routing, skills, context, and internal tooling).

## 1. Scope guard and downstream isolation

- **Verify repo identity before applying:** Confirm the active repository root contains EFES-only markers (`scripts/Apply-Efes.ps1`, `templates/project/AGENTS.md`, and `tests/Test-Efes.ps1`). If any marker is missing, you are in a downstream project — do **not** apply this policy.
- **Never export downstream:** Do not copy, link, or embed this policy into `templates/project/`, `scripts/Apply-Efes.ps1`, shared `skills/`, or generated downstream `AGENTS.md` / routing instructions.
- **Downstream testing stays intact:** Projects built with EFES (including CMM engineering accuracy and EKIptv playback/device testing) retain their own functional, integration, regression, UI, performance, security, and acceptance suites.
- **Preserved invariants:** Founder eligibility, Smart Routing and Design Chief routing, context/handoff (`wrap-session`, `docs/memory/`), and project-specific safety requirements remain unchanged.

## 2. Evidence-first research

- Check relevant local evidence first (`docs/`, ADRs, specs, git history), then run targeted web research for unfamiliar approaches, libraries, compatibility, upstream skills, or technical decisions.
- Prefer official documentation, upstream repositories, release notes, and credible published benchmarks. Cite URLs, versions, and limitations. Reuse valid findings within and across tasks.
- Skip web search for trivial changes or facts already established locally.
- Use web evidence to shortlist solutions and eliminate speculative local experiments. External benchmarks never prove local code works or saves tokens.
- If web access is unavailable, state the limitation and rely on local evidence or minimal necessary inspection. Never fabricate verification.

## 3. Task-tiered validation budget (EFES repo only)

| Tier | Typical EFES work | Validation requirement |
| --- | --- | --- |
| **Simple** | Docs, memory bank, typos, minor copy | Direct edit + 0–1 targeted check (native read, link/path check). Skip `Test-Efes.ps1` and benchmarks. |
| **Moderate** | Single skill, scoped script or test update | Brief research if needed + implementation + one focused changed-scope pass (`./tests/Test-Efes.ps1 -Scope <slice>` on one shell). |
| **Complex** | Multi-file routing, upgrade hashes, template/contract changes | Concise research-backed plan + risk-based tests (`./tests/Test-Efes.ps1` on one shell; add `-WithGraphify` only if Graphify/map code changed). |
| **Critical** | Security, file-preservation invariants, cross-shell regression, release/PR milestone | Full independent validation (`pwsh` + `powershell`, `-WithGraphify` if applicable) and required approval gates. |

## 4. Local execution budget

- Prefer native file read, search, and edit tools and focused commands over wrapping operations in PowerShell. Batch independent lightweight operations, reuse shell sessions where supported, and avoid spawning repeated `.ps1` processes. Never disable security policy or bypass permissions.
- Keep necessary install, bootstrap, and test scripts (`Apply-Efes.ps1`, `Query-CodeMap.ps1`, `Test-Efes.ps1`) intact; do not blanket-ban PowerShell.
- Default to **one focused validation pass** after implementation. Run extra passes only for a concrete failure, changed inputs, or critical risk.
- Reuse valid prior results when inputs are unchanged. Stop repeating the same failed command without new evidence.
- Do not automatically run full evaluation suites, benchmark harnesses (`benchmarks/token-cost/Run-Benchmark.ps1`, `tests/Invoke-DesignRoutingComparison.ps1`), multi-agent reviews, or repeated dry-runs after small changes. Run broad evaluations only at milestones, material architecture changes, regressions, or explicit user request. Never run a standalone benchmark solely to prove this policy on every task.

## 5. Reporting

Keep output concise: summarize the implementation, essential evidence, exact tests actually run (with exit status), and any omitted checks. Never claim unrun tests passed.
