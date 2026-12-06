# Windows Codex bootstrap regression — 2026-12-06

**Task 06 gate passed after both fixes.** `BootstrapRegression` exited `0` with 12 passing fixture groups on both PowerShell editions.

## Fix verification

| Check | Result on PowerShell 7.7 and Windows PowerShell 5.1 |
| --- | --- |
| Unchanged rerun | Zero project filesystem events and identical file hashes. An unchanged install also reran successfully with project-root file creation denied. |
| Actual write and recovery authorization | Fresh installation and interrupted recovery both stopped when root file creation was denied. Their file snapshots were preserved. |
| Late failure and interrupted recovery | Rollback and recovery restored file contents and removed all empty directories introduced by the failed transaction. The pre-existing empty directory survived, and the same bootstrap retried without conflicts. The verifier returned exit `1` for the failed install. |

The focused fixture commits after the fixes were `81b360de52f853282861a2574065a7b90e39c30f` on PowerShell 7.7 and `4742cb1834ed4b8382981337df8e4f31a5ca3488` on Windows PowerShell 5.1. On both shells `-Scope All` exited `0` with 27 passing groups and `-Scope Graphify` exited `0` with five passing groups using the local Graphify runtime. The commands below reproduce the bootstrap checks. The remaining sections record the initial failed gate and its evidence.

## Tested revisions and commands

- Checkout HEAD was `a69d0d3e9e9c43f2a0f095f59be6437646968bb8` with the Task 02–05 working-tree changes. The focused run on both shells used the disposable source pin `1a5e5617cc7d848937d903f2df5faf9f4341b972` and invoked the exact marked [Task 03 runbook block](project-bootstrap.md). The launcher runs the unchanged [Task 05 verifier](project-readiness.md).
- The local public `v1.0.0` baseline was extracted from `13000bb7a7e01636690656e60fe8a2cfece78f45`. Its annotated tag object was `7fa86acdc7f34254cafe3dcf5090ba49b21dace8`. The upgrade target is a newer approved fixture commit with the checkout's existing `1.0.0` release label. The [Update scope](../../tests/Test-Efes.ps1) separately tests the synthetic `1.0.0` to `1.1.0` version upgrade.
- Windows 11 Pro build `26300`, Git `2.52.0.windows.1`, PowerShell `7.7.0`, and Windows PowerShell `5.1.26100.9818`. Git fetched only from disposable local sources. The canonical URL variant used a process-local rewrite to the fixture and the explicit offline variant took the reviewed checkout path.

```powershell
pwsh -NoProfile -File ./tests/Test-Efes.ps1 -Scope BootstrapRegression
powershell.exe -NoProfile -File ./tests/Test-Efes.ps1 -Scope BootstrapRegression
pwsh -NoProfile -File ./tests/Test-Efes.ps1 -Scope All
powershell.exe -NoProfile -File ./tests/Test-Efes.ps1 -Scope All
```

| Scope | PowerShell 7.7 exit | Windows PowerShell 5.1 exit | Result |
| --- | --- | --- | --- |
| `BootstrapRegression` | `1` | `1` | 12 passing fixture groups on each shell. Both acceptance gaps reproduced. |
| `All` | `0` | `0` | 27 passing groups on each shell, including the legacy SemVer updater and its rollback cases. |

The focused scope requires the local baseline Git object and asserts the acceptance gate. The default suite retains its invariant checks and reports the repeat-write observation without enforcing the gate. Each test process uses its own temporary directory and updater cache. Inside the [bootstrap fixture](../../tests/Test-ProjectBootstrap.ps1), `& $run` executes the extracted runbook block with the existing input variables. The nontrivial dry-run uses `& $pinnedApply @pin -DryRun` where `$pin` sets `Path`, `ExpectedCommit`, and `Offline`. Raw failure cases assert the launcher throws before returning an envelope. The separate verifier invocations check the actual script exit code.

A preliminary PowerShell 7.7 full-suite run hit a test environment leak. Restoring an absent `GIT_ALLOW_PROTOCOL` as an empty string made the following updater fixture's `git ls-remote` exit `128` with `transport 'file' not allowed`. The same local command exited `0` with the variable unset. The fixture now reinstates absence explicitly. This correction applies to the test process environment.

## Regression matrix

| Scenario | Result | Windows fixture evidence |
| --- | --- | --- |
| Clean bootstrap from the canonical URL path | PASS | Fixture began without an EFES checkout. Local Git transport resolved the approved source pin. Files went from 18 to 254 including Git metadata. Readiness returned `1` with Codex intentionally absent from `PATH`. |
| Unchanged bootstrap rerun | **FAIL — Task 03** | `Added=0`, `Updated=0`, exact before/after file snapshot. The watcher recorded `Created` and `Deleted` for one `.efes-bootstrap-probe-<id>` at the project root. |
| Zero-write dry-run | PASS | Pinned plan classified `smart-routing` as outdated. Identical file snapshot and zero filesystem events. |
| Upgrade public baseline through the reviewed offline path | PASS | Receipt adopted the approved pin and `codex-v1`. The managed router updated, and customized `AGENTS.md` was preserved and reported as a readiness conflict with exit `1`. |
| Dirty checkout and user files | PASS | HEAD, `.git/index`, customized rules, handoff, staged and unstaged code, and untracked file bytes were preserved. Scoped Git status stayed ` M AGENTS.md`, `MM app.txt`, `?? untracked.txt`. |
| Missing or old pin, version mismatch, incompatible receipt, and denied writes | PASS | Launcher threw for failed preflights. A schema-99 receipt and a root with denied file creation retained their file snapshots. The standalone verifier exited `1` in both cases. The controlled Task 05 probes also returned `1` for the wrong pin and a false version label. |
| Interrupted apply and recovery | PASS | Injected an `in_progress` journal with a modified file backup and a partial addition. Dry-run threw, verify-only reported `1`, and both preserved the interrupted snapshot. The same launcher recovered the journal and restored the original file snapshot. The known rules conflict continued to block readiness. |
| Late receipt write failure and retry | **PARTIAL — Task 04** | Denied file creation in `docs/efes` after seeding the existing licenses. The watcher proved `AGENTS.md` was created and then removed. File snapshot matched, journal was removed, and verifier exited `1`. The rollback left 91 empty directories. Removing the temporary deny allowed a conflict-free retry. |
| Real GitHub acquisition, an actual process kill, and fresh-chat READY | UNRUN | The regression uses local transport, a controlled interrupted journal, and controlled client evidence. Claude Code and Antigravity were outside this Windows Codex gate. |

## Initial failure evidence

The original `WRITE EVENT` lines captured the permission probe during the unchanged rerun. The late-failure fixture denies creation of the temporary `.efes-json-<id>` in `docs/efes`. Its `AGENTS.md` events prove that the failure reached the transaction. The original restore replay left empty directories. The current [permission check](../../scripts/EfesUpdate.ps1#L542) runs at the first write or recovery, and [restore](../../scripts/EfesUpdate.ps1#L605) removes directories recorded as new once they are empty. The fixture restores its original ACL before retrying.

PowerShell 7.7 evidence with abbreviated SHA-256 digests:

```text
EVIDENCE repeat tree 82722DAE3DE9…->82722DAE3DE9… readiness=1 events=2
WRITE EVENT Created .efes-bootstrap-probe-d3a7458d1b874d3ab50d18074adf2e91
WRITE EVENT Deleted .efes-bootstrap-probe-d3a7458d1b874d3ab50d18074adf2e91
PASS pinned dry-run planned tree 1D573F660887…->1D573F660887… events=0
PASS interrupted recovery: recovered=True, journal removed, tree 1E15DB8C6759…->1E15DB8C6759…, readiness=1
PASS late apply failure: AGENTS.md created then rolled back, journal removed, tree 535BE861B10D…->535BE861B10D…, verifier=1
EVIDENCE rollback residual directories=91
```
