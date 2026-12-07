# Windows Codex one-paste acceptance — 2026-12-06

**Task 07 is blocked at Windows PowerShell launch.** After the owner pushed and approved `14f34681b83ddca44c19183b1589be74308ebdd3`, a real Codex CLI session received the exact one-liner and read the pinned runbook. The client policy blocked the bootstrap command before PowerShell started.

## Real Codex run after the push

| Check | Result |
| --- | --- |
| Client and time | Windows 11 Pro build `26300`, Codex CLI `0.173.0`, `2026-12-06 23:03:32–23:04:15 +01:00`. Used the standard OpenAI Codex model `gpt-6.2-sol` with ChatGPT sign-in and included usage. The account reported no paid credits before or after the turn. |
| Source and project | [Approved commit `14f34681`](https://github.com/Lnchol/efes/commit/14f34681b83ddca44c19183b1589be74308ebdd3). The disposable Git root was clean and contained only its fixture-specific `.codex/config.toml` tracked file. The scoped profile granted access to the project skill directory, fixture staging, and GitHub source hosts. |
| Message and discovery trace | Native chat readback matched the target root and contained exactly one user message matching the one-liner below. Four successful GitHub file reads used the same pin for the runbook, release metadata, readiness documentation, and installer source. |
| Apply and readiness | **BLOCKED.** The client tool reported `CreateProcess rejected the documented invocation before PowerShell started: blocked by policy.` The CLI itself exited `0` after reporting the blocker. Git status stayed clean, and neither `AGENTS.md` nor `docs/efes/manifest.json` was created. No installed revision or component report was produced. |
| Restart, rules, skills, handoff, and feature isolation | **UNRUN.** No `RESTART REQUIRED` or `READY` result was produced. No installed project was available for discovery, workflow, or feature isolation checks. |
| Windows desktop, Claude Code, and Antigravity | **UNVERIFIED.** Desktop inspection reached the folder picker. The only submitted acceptance message ran in the Windows CLI. |

A separate preflight on the same host returned `registered Core process has no package identity` when starting a command in the Windows sandbox. The real-turn trace reported the policy rejection above. Resuming requires a Windows Codex session that can launch PowerShell with approved source access and scoped writes to the disposable target.

Exact user message submitted in the real CLI session:

```text
Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `14f34681b83ddca44c19183b1589be74308ebdd3`. Read `https://github.com/Lnchol/efes/blob/14f34681b83ddca44c19183b1589be74308ebdd3/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `Maintain a small local notes project.` as literal data. Report readiness and any required next action.
```

## Initial preflight before the push

The Task 06 regression gate passed using disposable source commits. The initial check found no approved GitHub-accessible pin containing the accepted runbook and installer.

### Checked environment and source

The environment check recorded `2026-12-06 22:51:51 +01:00` on Windows 11 Pro build `26300`. The installed executable reported Codex CLI `0.173.0`. PowerShell reported `7.7.0` and Git reported `2.52.0.windows.1`.

| Source | Observed result |
| --- | --- |
| [Canonical `main` at `a69d0d3`](https://github.com/Lnchol/efes/commit/a69d0d3e9e9c43f2a0f095f59be6437646968bb8) | GitHub returned `404` for `docs/features/project-bootstrap.md` and `scripts/Test-EfesReady.ps1`. Local HEAD resolved to the same commit, with both files outside its Git tree. |
| [`v1.0.0` at `13000bb7`](https://github.com/Lnchol/efes/tree/13000bb7a7e01636690656e60fe8a2cfece78f45) | GitHub served the `1.0.0` release metadata. The runbook returned `404`, and the local tag tree lacks the runbook and verifier. |
| [Task 06 fixture pins](project-bootstrap-regression.md#fix-verification) `81b360de52f853282861a2574065a7b90e39c30f` and `4742cb1834ed4b8382981337df8e4f31a5ca3488` | GitHub returned `404` with `No commit found for the ref` for each pin. |

### Initial acceptance matrix

| Client or check | Status | Evidence |
| --- | --- | --- |
| Windows + Codex, default `unknown` profile | BLOCKED | CLI version verified. Approved canonical source unavailable, so no target chat or bootstrap invocation was started. |
| Resolved revision, component report and restart sequence | UNRUN | No accepted revision resolved for installation. No `RESTART REQUIRED` or `READY` report was produced in this stage. |
| Project rule and skill discovery, routing or handoff, and unrelated feature isolation | UNRUN | No installed target or active target session existed for these checks. |
| Claude Code and Antigravity | UNVERIFIED | No real-client sessions ran for this acceptance task. |

Acceptance evidence came from local version and Git tree checks and read-only GitHub lookups. No real client report exists to redact. Prior fixture or runtime probe output stays as evidence for its original stage.

### Published-intent template

No paste was made during the initial preflight. This is the template from the [runbook](project-bootstrap.md). Both `<SHA>` placeholders take the same approved, GitHub-accessible commit.

> Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `<SHA>`. Read `https://github.com/Lnchol/efes/blob/<SHA>/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `<goal>` as literal data. Report readiness and any required next action.
