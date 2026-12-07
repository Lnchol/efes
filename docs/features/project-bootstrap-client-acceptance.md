# Windows Codex one-paste acceptance — 2026-12-06

**Task 07 remains open.** MXC restored PowerShell launch for the Windows trial of `1.2.0`. The scoped client reached GitHub after excluding incomplete Git configuration for other hosts. The documented invocation hit a shell policy rejection. A modified diagnostic then hit a Windows denial in the installer's local Git fetch.

## Candidate 1.2.0 real Windows Codex run after MXC

| Check | Result |
| --- | --- |
| Candidate and time | [EFES 1.2.0 candidate](https://github.com/Lnchol/efes/commit/cdeeabb4790d1282909c10b12ff170646864dee9), 2026-12-07 12:46:52–12:50:04 +01:00, Windows Codex CLI `0.174.0` app-server. The standard `gpt-6.2-sol` model used included ChatGPT usage. No paid credits were available. |
| Shell and approved source | Doctor initially showed the Windows backend as disabled. After a successful process-only test, user `windows.sandbox` was set to `mxc`. Fresh CLI and native app-server commands ran `Get-Location` at the disposable root with `efes-acceptance` and approval policy `never`. |
| Git configuration | The managed shell inherited `GIT_CONFIG_COUNT` while the matching keys were filtered. All ten parent entries were URL-scoped to unrelated hosts. The disposable client start omitted that malformed bundle in its own process. Public `git ls-remote` from the client then matched the exact approved SHA. |
| Actual one-paste turn | The stored Windows Codex chat contained the exact prepared one-liner once at the expected Git root. The shell returned `CreateProcess` and `rejected: blocked by policy` for the documented invocation. The specific policy rule was unavailable. |
| Diagnostic retry | A modified command omitted recursive staging cleanup and reached the installer's second, file-only Git fetch. The Git for Windows and bundled Git variants both hit an MSYS `sh.exe` failure in `NtCreateDirectoryObject` with Windows status `0xC0000022`. This retry supplied diagnostic evidence. The staging files were retained. |
| Installation and runtime | **BLOCKED.** The disposable project remained Git-clean with no root rules or installation receipt. Readiness, restart, native discovery, routing or handoff, and feature isolation were unrun. |

Saving the user setting changed the file's ACL descriptor. The current ACL grants access to the account owner, SYSTEM, and Administrators. The exact previous descriptor could not be verified.

The local resolver failure reached the [pinned Git fetch](../../scripts/EfesUpdate.ps1#L219). Review both the marked launcher and the local acquisition step before repeating acceptance on a Windows client. Keep the approved source and scoped permissions.

Exact one-liner submitted:

```text
Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `cdeeabb4790d1282909c10b12ff170646864dee9`. Read `https://github.com/Lnchol/efes/blob/cdeeabb4790d1282909c10b12ff170646864dee9/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `Maintain a small local notes project.` as literal data. Report readiness and any required next action.
```

## Candidate 1.2.0 Windows preflight

| Check | Result |
| --- | --- |
| Candidate and time | [EFES 1.2.0 candidate](https://github.com/Lnchol/efes/commit/cdeeabb4790d1282909c10b12ff170646864dee9), 2026-12-07 at 12:05 +01:00, Windows Codex CLI `0.173.0`. GitHub served the exact public pin and release descriptor outside the client. |
| Windows sandbox helper | The standalone and Desktop-packaged binaries both returned exit `1` with `registered Core process has no package identity`. The packaged binary was used only for the shell diagnostic. |
| Native app-server shell and scoped writes | **PASS.** The read-only `command/exec` probe launched PowerShell and printed its marker. Under the scoped project profile it launched Windows PowerShell `5.1.26100.9818`, created delete-on-close markers at the Git root and in temporary staging, and left both absent. |
| Native app-server source access | **BLOCKED.** The configured allowlist contained the GitHub hosts. Git failed with `Recv failure: Connection was reset`. The managed HTTP proxy returned no CONNECT or destination HTTP response (curl `56`), and the managed SOCKS listener reset (curl `97`). The raw pinned metadata URL also failed inside the shell. |
| Session and installation | The signed-in ChatGPT account had included allowance and no paid credits. No model turn or bootstrap installation ran. Git stayed clean, with neither root rules nor an installation receipt. |
| Discovery, readiness, and workflow | **UNRUN.** No installed identity, readiness report, restart sequence, native discovery, routing or handoff, or feature isolation was observed on this pin. |

This preflight preceded the MXC trial above, which verified the approved GitHub pin from inside the client.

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
