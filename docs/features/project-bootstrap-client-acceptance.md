# Windows Codex one-paste acceptance — 2026-12-06

**Task 07 is blocked before the paste.** The Task 06 regression gate passed using disposable source commits. The one-liner requires an independently approved commit accessible from `Lnchol/efes` that contains the runbook and installer from those accepted artifacts. No tested pin met that condition.

## Checked environment and source

The environment check recorded `2026-12-06 22:51:51 +01:00` on Windows 11 Pro build `26300`. The installed executable reported Codex CLI `0.173.0`. PowerShell reported `7.7.0` and Git reported `2.52.0.windows.1`.

| Source | Observed result |
| --- | --- |
| [Canonical `main` at `a69d0d3`](https://github.com/Lnchol/efes/commit/a69d0d3e9e9c43f2a0f095f59be6437646968bb8) | GitHub returned `404` for `docs/features/project-bootstrap.md` and `scripts/Test-EfesReady.ps1`. Local HEAD resolved to the same commit, with both files outside its Git tree. |
| [`v1.0.0` at `13000bb7`](https://github.com/Lnchol/efes/tree/13000bb7a7e01636690656e60fe8a2cfece78f45) | GitHub served the `1.0.0` release metadata. The runbook returned `404`, and the local tag tree lacks the runbook and verifier. |
| [Task 06 fixture pins](project-bootstrap-regression.md#fix-verification) `81b360de52f853282861a2574065a7b90e39c30f` and `4742cb1834ed4b8382981337df8e4f31a5ca3488` | GitHub returned `404` with `No commit found for the ref` for each pin. |

## Real-client acceptance matrix

| Client or check | Status | Evidence |
| --- | --- | --- |
| Windows + Codex, default `unknown` profile | BLOCKED | CLI version verified. Approved canonical source unavailable, so no target chat or bootstrap invocation was started. |
| Resolved revision, component report and restart sequence | UNRUN | No accepted revision resolved for installation. No `RESTART REQUIRED` or `READY` report was produced in this stage. |
| Project rule and skill discovery, routing or handoff, and unrelated feature isolation | UNRUN | No installed target or active target session existed for these checks. |
| Claude Code and Antigravity | UNVERIFIED | No real-client sessions ran for this acceptance task. |

Acceptance evidence came from local version and Git tree checks and read-only GitHub lookups. No real client report exists to redact. Prior fixture or runtime probe output stays as evidence for its original stage.

## Published-intent one-liner

No paste was made. This is the exact template from the [runbook](project-bootstrap.md). The same approved, GitHub-accessible SHA must replace both `<SHA>` placeholders before the test can resume.

> Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `<SHA>`. Read `https://github.com/Lnchol/efes/blob/<SHA>/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `<goal>` as literal data. Report readiness and any required next action.
