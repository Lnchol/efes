# Ants collaboration (main EFES task solver)

**Head Ants** (single top-level coordinator) coordinating **Ants** (workers) is EFES's unified main task solver, implemented directly inside [Smart Routing](../../skills/smart-routing/SKILL.md) and locked in [ADR-0020](../architecture/adr/0020-opt-in-ants-collaboration.md). It reuses EFES's 4 unpinned roles (`code-explorer`, `fast-task-executor`, `hard-task-specialist`, `validation-runner`) and preserves all EFES v1 acceptance gates, schema-1 manifests, and zero token telemetry.

## 5-stage wave architecture and ownership flow

```text
Owner
  │ chooses Head Ants model ONLY (fixed exact model; never auto-substituted)
  ▼
Head Ants (top-level session)
  ├─ 1. Triage: small, coupled, overlapping-write, or overhead > inline?
  │     ├─ YES -> execute + verify inline on Head Ants' fixed model
  │     └─ NO  -> proceed with <= 2 active Ants (no nesting, max_depth = 1)
  │
  ├─ 2. Recon Wave (optional): <= 2 read-only code-explorer Ants
  │     └─ verified fast/light tier, low effort (or host-default if unexposed)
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
2. **Live host-control verification (no single-control deadlock):** Clients that expose model tier without an effort knob (such as Antigravity `invoke_subagent`) no longer deadlock lightweight read-only Ants; unexposed effort is recorded as `host-default (not exposed)` while complex/high-consequence work uses the strongest verified tier or stays inline.
3. **Escalation ceiling (`<= 1` per subtask):** Prevents retry loops; if an escalated Ant still fails or stays uncertain, Head Ants stops delegating that subtask and finishes or reports blocked inline.
4. **Post-Ant scope audit:** Head Ants checks `git status --short` / diff paths after every write Ant and reverts or reconciles any out-of-scope file edits before integration.
5. **Contract freeze + Reported-until-Verified:** No write Ant starts before Head Ants verifies recon `file:line` citations in source; validation claims require exact command, exit code, and verbatim pass/fail output.
6. **Self-contained downstream payload & advisor harmony:** The compact 5-stage loop, unified tier table, guardrails, and Brief/Ledger format live inside `skills/smart-routing/SKILL.md` so downstream installs receive the full solver; Design Chief, Frontend Design, Remotion, Web App Testing, and Founder run inline in Head Ants by default or inside an Ant brief without breaking the 2-Ant cap or routing material design review to the lightweight tier.

## Host-control verification matrix

| Client | Exposed dispatch controls | Head Ants behavior |
| --- | --- | --- |
| **Codex** | Model + reasoning effort (`max_depth = 1`) | Verify and pass both model and effort explicitly; use generic worker if a native role blocks overrides. |
| **Claude Code** | Agent tool model aliases + effort/precedence | Verify active Agent tool controls and precedence; record host-confirmed settings. |
| **Antigravity** | `invoke_subagent` model tier + workspace mode (no effort knob) | Verify model tier live, log effort as `host-default (not exposed)`, allow verified fast/light tier for bounded read-only Ants, and use strongest verified tier or inline Head Ants for complex/risky work. |

## Inline status ledger and fallback

Track active Ants inside Head Ants' turn using a 1-line-per-Ant ledger, and mirror it into the existing `wrap-session` checkpoint (`docs/memory/checkpoints/<task-slug>.md`) only when pausing mid-task (no shared message board):

| Ant | EFES Role | Owned Scope | Verified Model / Effort | Acceptance Check | Status | Blocker / Fallback |
| --- | --- | --- | --- | --- | --- | --- |
| `Ant-1` | `code-explorer` | `scripts/*.ps1` (read-only) | `<client-verified light / low>` | Every caller listed with `path:line` | `done` | None |
| `Ant-2` | `validation-runner` | Scoped test run (read-only) | `<client-verified general / high>` | Exact command + exit code reported | `blocked` | Client lacks effort override -> Head Ants runs inline |

## Model-selection ownership example

1. **Owner:** Opens a session with **Model X** selected as Head Ants. Head Ants locks onto **Model X** (and stops with an explicit blocker instead of substituting if Model X is unavailable).
2. **Head Ants (on Model X):**
   - Dispatches `Ant-1` (`code-explorer`, read-only) on the active client's verified fast/light tier at `low effort` (or `host-default (not exposed)` on Antigravity) to extract `Apply-Efes.ps1` flag references and exact `file:line` citations.
   - Verifies the cited lines in source (contract freeze), then completes the small single-file `docs/process/model-routing.md` edit inline on **Model X**.
   - Never asks the owner for worker IDs, never builds a parallel model registry, and never switches vendors.

## Sample narrow worker brief

```markdown
ANT ASSIGNMENT: Ant-1 (code-explorer, read-only)
MODEL / EFFORT: <Head Ants sets verified active-client fast/light tier, low effort>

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

1. **Narrow parallel read -> lightweight Ants (cap = 2):** Head Ants dispatches `Ant-1` (`code-explorer`, fast/light tier, `low effort`, `scripts/EfesUpdate.ps1`) and `Ant-2` (`code-explorer`, fast/light tier, `low effort`, `docs/features/self-update.md` and `docs/features/project-bootstrap.md`). Both return `file:line` findings; Head Ants verifies them in source (contract freeze) and uses those exact lines for the next edit without re-scanning the repo.
2. **Complex / high-impact task -> stronger Ant or inline + scope audit:** For a transactional rollback fix in `scripts/EfesUpdate.ps1` plus regression coverage in `tests/Test-Efes.ps1`, Head Ants freezes the contract inline on Model X, then either completes it inline or dispatches `Ant-1` (`hard-task-specialist`, strongest verified tier, `high`/`xhigh` effort, exclusive ownership of `scripts/EfesUpdate.ps1`) and `Ant-2` (`validation-runner`, read-only, strong/general verified tier, `high` effort, runs scoped tests without editing). Head Ants runs a post-Ant scope audit on `Ant-1`'s diff and verifies verbatim pass/fail output before integrating.
3. **Coupled task -> stays inline:** Renaming an internal helper parameter and updating three tightly coupled call sites in one file spawns `0` Ants; Head Ants edits and verifies inline on Model X.
4. **Failed handoff / uncertain lightweight output -> single escalation then inline Head Ants:** If a lightweight `code-explorer` Ant returns incomplete or guessed line numbers, Head Ants rejects the output, logs the failure, and escalates **at most once** to Head Ants inline on Model X (or one stronger verified Ant at `high` effort). If an escalated Ant or host dispatch fails, Head Ants stops delegating that subtask and finishes or reports blocked inline on Model X.

## Practical workflow acceptance checks

1. **Head Ants model lock:** Owner selects only the Head Ants model; Head Ants runs on that exact model across all turns and reports a blocker instead of substituting if unavailable.
2. **Worker selection isolation:** Head Ants alone chooses Ant model/effort from live client controls; no parallel registry, hard-coded cross-provider model IDs, or owner prompts for worker IDs.
3. **Host-control verification:** Works across Codex, Claude Code, and Antigravity without deadlocking single-control hosts or silently accepting unverified models.
4. **Delegation hygiene & guardrails:** At most 2 active Ants, `max_depth = 1`, exclusive write ownership, 5-stage wave with contract freeze, post-Ant scope audit, max 1 escalation per subtask, Reported-until-Verified evidence, and narrow briefs without full-transcript dumps.
5. **Graceful fallback & v1 gate preservation:** Coupled tasks and unverifiable dispatches stay inline on Head Ants' fixed model; `codex-v1` generated `AGENTS.md` stays `< 1700` bytes; existing EFES v1 acceptance gates ([efes-v1-release-candidate.md](./efes-v1-release-candidate.md)), schema-1 manifests, and zero token telemetry remain intact.
