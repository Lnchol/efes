# Ants collaboration (main EFES task solver)

**Head Ants** coordinates **Ants** through [Smart Routing](../../skills/smart-routing/SKILL.md). [ADR-0020](../architecture/adr/0020-opt-in-ants-collaboration.md) defines the workflow and [ADR-0021](../architecture/adr/0021-verified-pdf-routing.md) defines worker eligibility. The four unpinned roles are `code-explorer`, `fast-task-executor`, `hard-task-specialist`, and `validation-runner`.

## Document intake before triage

For Astra or Sol sessions, [ADR-0022](../architecture/adr/0022-terra-document-intake.md) takes precedence over all inline defaults below. Terra reads task documents first, even a single page. Verify a read-only Terra worker at high reasoning with a harmless sample in the intended format. Require a brief with source locations, evidence and uncertainties before analysis. If Terra cannot read a source, defer that part and work on independent tasks. Never substitute Astra or Sol for the first read.

## 5-stage wave architecture and ownership flow

```text
Owner
  │ chooses Head Ants model ONLY (fixed exact model; never auto-substituted)
  ▼
Head Ants (top-level session)
  ├─ 1. Triage after document intake: small, coupled, overlapping-write, or overhead > inline?
  │     ├─ YES -> execute + verify inline on Head Ants' fixed model
  │     └─ NO  -> proceed with <= 2 active Ants (no nesting, max_depth = 1)
  │
  ├─ 2. Recon Wave (optional): <= 2 read-only code-explorer Ants
  │     └─ verified general-purpose tier at high effort or higher
  │
  ├─ 3. Contract Freeze (Head Ants)
  │     └─ verify cited file:line in source; freeze interfaces & exclusive paths
  │
  ├─ 4. Build Wave: <= 2 exclusive-write Ants (never same file)
  │     └─ general or most-capable verified tier, high+ effort
  │
  └─ 5. Verify & Integrate (Head Ants)
        ├─ post-Ant scope audit (git status / diff path check)
        ├─ escalate at most 1x per subtask on uncertain/failing output (no blind retry)
        ├─ independent verification (Head Ants or read-only validation-runner)
        └─ integrate & update existing handoff only if needed
```

### Six defects resolved in main-solver Ants

1. **Unified single policy:** Eliminated the split-brain conflict between legacy `## Delegation` and opt-in Ants; one canonical section in `skills/smart-routing/SKILL.md` governs all tasks.
2. **Live host verification:** Set high reasoning or higher for every worker. Verify Terra before document intake. Other sessions retain the bounded PDF sample check.
3. **Escalation ceiling (`<= 1` per subtask):** Ask Terra once for missing evidence, then identify unresolved gaps. Other work can escalate once within the authorized scope.
4. **Post-Ant scope audit:** Head Ants checks `git status --short` / diff paths after every write Ant and reverts or reconciles any out-of-scope file edits before integration.
5. **Contract freeze + Reported-until-Verified:** No write Ant starts before Head Ants verifies recon `file:line` citations in source; validation claims require exact command, exit code, and verbatim pass/fail output.
6. **Downstream workflow and advisors:** The workflow, eligibility rules, and brief live in the installed skill. Design Chief, Frontend Design, Remotion, Web App Testing, and Founder run inline by default or inside an eligible non-PDF worker brief within the two-worker cap.

## Host-control verification matrix

| Client | Exposed dispatch controls | Head Ants behavior |
| --- | --- | --- |
| **Codex** | Model + reasoning effort (`max_depth = 1`) | Verify and pass both model and effort explicitly; use generic worker if a native role blocks overrides. |
| **Claude Code** | Agent tool model aliases + effort/precedence | Verify active Agent tool controls and precedence; record host-confirmed settings. |
| **Antigravity** | Inspect the live controls. A surface may expose model tier and workspace mode only. | Without verified settings, defer mandatory Terra reading and handle other work inline. |

## Inline status ledger and fallback

Track active Ants inside Head Ants' turn using a 1-line-per-Ant ledger, and mirror it into the existing `wrap-session` checkpoint (`docs/memory/checkpoints/<task-slug>.md`) only when pausing mid-task (no shared message board):

| Ant | EFES Role | Owned Scope | Verified Model / Effort | Acceptance Check | Status | Blocker / Fallback |
| --- | --- | --- | --- | --- | --- | --- |
| `Ant-1` | `code-explorer` | `scripts/*.ps1` (read-only) | `<client-verified general / high>` | Every caller listed with `path:line` | `done` | None |
| `Ant-2` | `validation-runner` | Scoped test run (read-only) | `<client-verified general / high>` | Exact command + exit code reported | `blocked` | Client lacks effort override -> Head Ants runs inline |

## Model-selection ownership example

1. **Owner:** Opens a session with **Model X** selected as Head Ants. Head Ants locks onto **Model X** (and stops with an explicit blocker instead of substituting if Model X is unavailable).
2. **Head Ants (on Model X):**
   - Dispatches `Ant-1` (`code-explorer`, read-only) on the active client's verified general-purpose tier at high reasoning to extract `Apply-Efes.ps1` flag references and exact `file:line` citations.
   - Verifies the cited lines in source (contract freeze), then completes the small single-file `docs/process/model-routing.md` edit inline on **Model X**.
   - Never asks the owner for worker IDs, never builds a parallel model registry, and never switches vendors.

## Sample narrow worker brief

```markdown
ANT ASSIGNMENT: Ant-1 (code-explorer, read-only)
MODEL / EFFORT: <Head Ants sets verified active-client general-purpose tier, high reasoning>

SCOPE
Extract every reference to `policyExcludedComponents` and `excludedComponents` in the installer and test suite.

EXACT PATHS / SYMBOLS
- scripts/Apply-Efes.ps1
- scripts/EfesUpdate.ps1
- tests/Test-Efes.ps1

CONSTRAINTS
- Read-only; do not edit files, run mutating commands, or spawn workers.
- Do not read unrelated directories or forward the full chat transcript.
- Report only facts verified directly in source; flag any ambiguity explicitly.

EXPECTED OUTPUT (ONE DELIVERABLE)
Markdown table <= 200 words: `file:line | symbol | read/write behavior | notes`.

ACCEPTANCE CHECK
Every listed entry cites an exact verified `file:line` in the three paths above, or explicitly reports "no matches" for a file with zero hits.
```

## Review scenarios (Head Ants model fixed across all four)

Assume the owner selected **Model X** for Head Ants in every scenario below.

1. **Independent recon:** For substantial independent reads, dispatch up to two `code-explorer` workers on verified general-purpose models at high reasoning. Verify their `file:line` findings before editing.
2. **High-impact rollback fix:** Head Ants owns the risky implementation inline. An eligible `validation-runner` may independently run scoped tests. If the user expressly authorizes a specialist for the fix, freeze the contract and check the specialist's diff and test evidence before integration.
3. **Coupled task -> stays inline:** Renaming an internal helper parameter and updating three tightly coupled call sites in one file spawns `0` Ants; Head Ants edits and verifies inline on Model X.
4. **PDF figure selection:** With Astra selected, verify Terra on a harmless rendered page. Terra identifies the figure, page and caption and flags unreadable labels. Astra uses that brief. If Terra is unavailable, the figure selection stays pending.

## Practical workflow acceptance checks

1. **Head Ants model lock:** Owner selects only the Head Ants model; Head Ants runs on that exact model across all turns and reports a blocker instead of substituting if unavailable.
2. **Worker selection isolation:** Head Ants alone chooses Ant model/effort from live client controls; no parallel registry, hard-coded cross-provider model IDs, or owner prompts for worker IDs.
3. **Host-control verification:** Use only hosts and roles that can apply and verify the chosen model and high reasoning or higher. Defer mandatory intake when Terra cannot be verified.
4. **Delegation hygiene & guardrails:** At most 2 active Ants, `max_depth = 1`, exclusive write ownership, 5-stage wave with contract freeze, post-Ant scope audit, max 1 escalation per subtask, Reported-until-Verified evidence, and narrow briefs without full-transcript dumps.
5. **Graceful fallback & v1 gate preservation:** Outside mandatory intake, coupled tasks and unverifiable dispatches stay inline. Generated `codex-v1` instructions stay under 1,700 bytes. Preserve the [EFES v1 acceptance gates](./efes-v1-release-candidate.md), schema-1 manifests and zero token telemetry.
