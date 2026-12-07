# ADR-0020 — Head Ants and Ants as the main EFES task solver

## Status

Accepted. Supersedes the blanket `high`-effort floor in [ADR-0015](./0015-high-worker-effort.md) for bounded, independent read-only Ants while retaining `high` (or `xhigh`) effort for edits, complex reasoning, and consequential verification. Extends [ADR-0011](./0011-session-verified-routing.md) live dispatch verification and [ADR-0007](./0007-vendor-agent-role-pipeline.md) 4-role boundaries.

## Context

The initial opt-in Ants design surfaced six structural defects and operational obstacles when evaluated as EFES's primary task-solving workflow:

1. **Split-brain routing policy:** Separating `## Delegation` (blanket `high` + user worker overrides) from `## Opt-in Ants collaboration` (Head Ants-only worker selection + read-only lightweight Ants) created contradictory rules inside `skills/smart-routing/SKILL.md`.
2. **Single-control client deadlock:** Requiring both explicit `model` and explicit `effort` together deadlocked delegation on hosts such as Antigravity whose native `invoke_subagent` exposes model tier without a separate effort knob.
3. **Missing runtime failure-mode defenses:** No escalation ceiling (retry loop risk), no post-Ant scope audit for out-of-scope write drift, no explicit contract-freeze wave boundary before build Ants, no reported-until-verified evidence rule, and no explicit advisor boundary for Design Chief / Founder inside Ants.
4. **Downstream payload gap:** Downstream installs receive `templates/project/` and `skills/`, not `docs/features/`, so brief/ledger and wave rules must live concisely inside `skills/smart-routing/SKILL.md`.
5. **Startup entry-point mismatch:** `AGENTS.md`, `templates/project/AGENTS.md`, and `smart-routing` YAML frontmatter did not activate Head Ants and Ants as the main task solver.
6. **Upgrade continuity:** Promoting Ants in `templates/project/AGENTS.md` requires registering pre-Ants stock hashes in `$knownLegacyAgentsHashes` so existing projects upgrade cleanly.

## Decision

Make **Head Ants** (single top-level coordinator) coordinating **Ants** (workers reusing EFES's 4 unpinned access roles: `code-explorer`, `fast-task-executor`, `hard-task-specialist`, `validation-runner`) EFES's unified main task solver in [Smart Routing](../../../skills/smart-routing/SKILL.md):

- **Strict model-selection ownership:** The owner chooses **only** the Head Ants model. Head Ants must run on that exact model (or verified owner-selected session model) and never auto-upgrade, reroute, or substitute it; if unavailable, stop and report the blocker. Head Ants alone selects each Ant's model and reasoning effort from the active client's live dispatchable inventory without a parallel registry, provider addition, vendor switch, or asking the owner for worker IDs (explicit owner Ant overrides are honored only when verified eligible without altering Head Ants' model).
- **5-stage wave execution loop:** `1. Triage -> 2. Recon wave (optional, <= 2 read-only Ants) -> 3. Contract freeze (Head Ants verifies cited file:line in source) -> 4. Build wave (<= 2 exclusive-write Ants) -> 5. Verify & integrate (post-Ant scope audit + independent verification via Head Ants or read-only validation-runner)`.
- **Live host-control verification:** Verify every control the active client actually exposes (Codex: model + effort; Claude Code: model + effort/precedence; Antigravity: model tier + workspace mode). Never fabricate unexposed parameters; record unexposed effort as `host-default (not exposed)`. Allow verified fast/light tiers at `low effort` (or host-default if unexposed) strictly for bounded, low-consequence, independent **read-only** work; tier names such as Haiku, Hydrogen, and Terra are illustrative examples only, never hard-coded IDs or cross-provider claims. Keep `high` (or `xhigh`) effort for edits, complex reasoning, material Design Chief review, and consequential verification (or strongest verified tier / inline Head Ants if effort is unexposed).
- **Mandatory failure-mode guardrails:** Cap at **at most 2 active Ants**, `max_depth = 1` (no nesting), exclusive write ownership, **at most 1 escalation per subtask** on uncertain/contradictory/failing lightweight output (never blind retry; finish or block inline on Head Ants if still failing), **Reported-until-Verified** evidence checks, mandatory **post-Ant scope audit** on write Ants, inline-by-default advisors within the 2-Ant cap, and built-in compact brief + inline status ledger (reusing `wrap-session` checkpoints only on pause; no shared message board).

## Consequences

EFES now has one unified, conflict-free task solver across Codex, Claude Code, and Antigravity. Downstream installs receive the full Ants playbook inside `skills/smart-routing/SKILL.md` and stay under the `codex-v1` 1,700-byte `AGENTS.md` startup budget. Schema-1 manifests (`efes-release.json`, `docs/efes/manifest.json`), EFES v1 bootstrap acceptance gates, and zero token telemetry remain untouched.
