# EFES v1 release candidate handoff — 2026-12-06

**Release plan approved for `1.2.0`.** Final release sign-off requires a passing Task 07 on the final candidate commit.

**NOT READY for sign-off.** Task 07 is open. Windows Codex CLI received the exact one-paste instruction and read the pinned source. Client policy blocked PowerShell before the installer started, so the trial produced no readiness report. [Real-client acceptance record](project-bootstrap-client-acceptance.md#real-codex-run-after-the-push)

The previous fixture and real-client trial used [Lnchol/efes `14f34681b83ddca44c19183b1589be74308ebdd3`](https://github.com/Lnchol/efes/commit/14f34681b83ddca44c19183b1589be74308ebdd3). That commit declares `1.0.0`. The local candidate carries the same installer and verifier, the release guidance, and the `1.2.0` descriptor. See the [candidate verification record](../memory/progress.md#2026-12-07--efes-120-candidate-verification) for the local pin and suite results. [Pinned release descriptor](https://github.com/Lnchol/efes/blob/14f34681b83ddca44c19183b1589be74308ebdd3/efes-release.json)

**Planned version** — `1.2.0`, as requested by the owner. The pinned Windows entry point and verifier add capabilities, the persistent schemas remain at `1`, and the reviewed fixtures cover an upgrade from the existing `v1.0.0` baseline. The `v1.0.0` tag has annotated object `7fa86acdc7f34254cafe3dcf5090ba49b21dace8` and resolves to `13000bb7a7e01636690656e60fe8a2cfece78f45`. Its tree predates the one-paste workflow. `refs/tags/v1.2.0` did not resolve on GitHub in this review. “EFES v1” names the product milestone. [Existing release](https://github.com/Lnchol/efes/tree/v1.0.0) · [Upgrade evidence](project-bootstrap-regression.md#fix-verification)

## Stage evidence

| Stage | Reviewed evidence and limits |
| --- | --- |
| 01 · Baseline and support matrix | Recovered the original read-only matrix from the **Audit EFES bootstrap support matrix** chat. Clean baseline `a69d0d3e9e9c43f2a0f095f59be6437646968bb8`. The old path needed a reviewed checkout before Apply. Stock fixtures found 29 managed IDs, 27 bundles per layout, and 236 matching managed hashes. Both Windows shells passed 21 groups. The audit separated files on disk, verifiable versions, and live behavior, and selected Windows + Codex for first acceptance. [Task 01](https://trello.com/c/RKDHrEPW) · [Audited source tree](https://github.com/Lnchol/efes/tree/a69d0d3e9e9c43f2a0f095f59be6437646968bb8) |
| 02 · Pin release and components | Full SHA approval, exact Git resolution, compatible schema and release checks, and expected versus observed disk digests. Both persisted schemas stayed at `1`. [Pin and identity contract](self-update.md#approved-pin-and-component-evidence) · [Updater fixtures](../../tests/Test-Efes.ps1) |
| 03 · One project entry point | One PowerShell invocation stages the reviewed payload and calls existing Apply. It accepts a reviewed local checkout for offline use. Clean and existing Windows fixtures covered paths with spaces and preflight failures. The canonical URL was mapped to a local fixture for those tests. [Runbook](project-bootstrap.md) · [Bootstrap fixtures](../../tests/Test-ProjectBootstrap.ps1) |
| 04 · Install and wire | `codex-v1` reuses ownership, conflicts, exclusions, and transactions. Project-local rules, handoff and skill layouts are recorded. Customized and dirty inputs kept their hashes in fixtures. [Wiring map](project-bootstrap.md#profile-and-installed-wiring) · [Preservation tests](../../tests/Test-ProjectBootstrap.ps1) |
| 05 · Runtime readiness | Controlled fixtures cover `READY`, mismatch, missing dependency or auth, conflict, failed probe, and restart. A separate native Codex fixture observed the root rules and 25 repo skills, but the report required a restart because its active chat was at a different root. [Probe inventory and examples](project-readiness.md) · [Controlled probe tests](../../tests/Test-EfesReadiness.ps1) · [Native fixture observation](../memory/progress.md#2026-12-06--efes-v1-bootstrap-task-05) |
| 06 · Regression and recovery | Dual-shell fixture gate passed after the permission-probe and rollback fixes. It covered a zero-write repeat and dry run, the legacy upgrade and offline path, host-byte preservation, and recovery from a controlled interrupted journal and late write failure. An actual process kill was unrun. [Regression matrix](project-bootstrap-regression.md#fix-verification) |
| 07 · Real one-paste acceptance | **Blocked.** The 2026-12-06 trial demonstrated one prompt and pinned source reads in Codex CLI `0.173.0` on Windows 11 Pro build `26300`. The policy rejection occurred before PowerShell started. No install, verifier result, reload, rule/skill use, handoff, or feature isolation followed. [Redacted trial](project-bootstrap-client-acceptance.md#real-codex-run-after-the-push) |

## Candidate validation

Ran the commands below against the `14f34681` baseline on Windows on 2026-12-06. Run the same commands on the final `1.2.0` commit. The suites used disposable local Git fixtures and the existing Graphify `0.9.125` runtime.

```powershell
pwsh -NoProfile -File ./tests/Test-Efes.ps1 -Scope BootstrapRegression
powershell.exe -NoProfile -File ./tests/Test-Efes.ps1 -Scope BootstrapRegression
pwsh -NoProfile -File ./tests/Test-Efes.ps1 -Scope All -WithGraphify
powershell.exe -NoProfile -File ./tests/Test-Efes.ps1 -Scope All -WithGraphify
```

| Suite | PowerShell `7.7.0` | Windows PowerShell `5.1.26100.9818` |
| --- | --- | --- |
| `BootstrapRegression` | Exit `0`, 12 PASS groups | Exit `0`, 12 PASS groups |
| `All -WithGraphify` | Exit `0`, 32 PASS groups | Exit `0`, 32 PASS groups |

Both focused runs recorded `events=0` for unchanged repeat and dry run, identical snapshots across late write failure, zero residual directories after rollback, and verifier exit `1` for the failed install. The full suites also exercised controlled readiness and the native local Graphify runtime. The existing [GitHub CI run](https://github.com/Lnchol/efes/actions/runs/47706784802/job/146263034039) passed its base suite on both Windows shells for `14f34681`.

Read-only review checked the exact prompt in the guide against the acceptance record, local document links, the candidate SHA, and the original tag object and target. Task 08 did not start a new real-client trial. The native one-paste install and workflow remain pending from Task 07.

## One-paste operation and client matrix

Use the [setup guide](../../HOW-TO-USE.md#set-up-a-project) for the [exact line submitted](../../HOW-TO-USE.md#exact-instruction-submitted-in-the-windows-cli-trial), Windows and Codex prerequisites, offline input, and rollback and recovery. The [runbook from the recorded trial](https://github.com/Lnchol/efes/blob/14f34681b83ddca44c19183b1589be74308ebdd3/docs/features/project-bootstrap.md) supplies the single invocation.

| Client and profile | Install and identity evidence | Live one-paste status |
| --- | --- | --- |
| Windows Codex CLI, `unknown` default | Windows fixture install and verifier checks. The real trial read the approved commit but created no release receipt. | **Blocked** at PowerShell launch. First acceptance target. |
| Windows Codex CLI, `commercial_product`, `external_user_product`, `personal_internal`, and Graphify opt-in | Controlled profile and runtime fixtures. Founder is commercial-only in `codex-v1`. Graphify is off by default and becomes a required probe when selected. | **Unverified** for real one-paste use. |
| Windows Codex Desktop | No acceptance message was submitted. | **Unverified**. |
| Claude Code, any profile | Legacy import and skill mirror on disk. | **Unverified** for EFES v1. |
| Antigravity, any profile | Earlier discovery observations on a different setup. | **Unverified** for EFES v1. |

The actual failure was `CreateProcess rejected the documented invocation before PowerShell started: blocked by policy.` The outer Codex CLI exited `0` after reporting the blocker. No verifier ran. A real `READY` example for the one-paste path remains pending.

| Runtime example | Evidence and action |
| --- | --- |
| `READY` · exit `0` | The controlled success case reports `EvidenceSource: fixture` and a passing `runtime:codex-chat` for a fresh chat at the target root. |
| `NOT READY` · exit `1` | The controlled auth case has `runtime:codex-auth` blocked. Its next action is “Check sign-in in Codex and rerun verification.” |
| `RESTART REQUIRED` · exit `2` | Other required checks passed and chat context needs a fresh start. Open a new chat at the same root and run verify-only. |

See the [human and JSON report contract](project-readiness.md) for per-capability fields and redacted examples.

## Proposed changelog since `v1.0.0`

- Add one reviewed-commit Windows Codex bootstrap with the same entry point for remote and explicit offline sources.
- Verify release provenance and compatible metadata, and report expected versus observed component digests using the existing schema-1 receipt and component catalog.
- Apply project-local wiring through the existing updater. Preserve customized inputs and surface conflicts. Keep Graphify explicit and Founder commercial-only under the new profile.
- Add human and JSON readiness reporting, native project and chat probes, and a distinct restart status.
- Harden update recovery and reruns with scoped locking, safe restoration, zero-write unchanged bootstrap, and cleanup of new empty directories after rollback.

## Owner sign-off checklist

- [x] Approve the release plan and select `1.2.0` as the planned version.
- [ ] Prepare and approve the full SHA of the final `1.2.0` candidate, including its version descriptor, and rerun the dual-shell fixtures on that pin.
- [ ] Run the one-liner with that same pin in a disposable clean Git project. Use a Windows Codex session authorized for PowerShell, temporary storage, approved source access, and scoped project writes.
- [ ] Complete Task 07. Capture the redacted versioned report, the verified component statuses, rule and skill discovery, one routing or handoff workflow, and evidence that unrelated features stayed unloaded. If restart is required, capture the initial status and the verified fresh-chat result.
- [ ] Review the final candidate tree, changelog, and compatibility evidence before release sign-off.
- [ ] Review the [fixed-weight readiness gates](https://trello.com/c/AmfE872D) before any score adjustment. Keep the 100-point denominator and the 45/35/20 category totals. Quota-aware continuation is outside this candidate's acceptance scope.
- [ ] Decide separately whether to authorize tagging and publication once the real-client evidence passes. The existing `v1.0.0` tag is the historical baseline.
