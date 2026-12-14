# How to use Efes

## Set up a project

Windows + Codex is the first acceptance target. The real CLI trial verified the `1.2.0` pin. The documented invocation hit a shell policy rejection, and a diagnostic retry hit a Windows denial in the installer's local Git fetch. Windows Codex Desktop, Claude Code, and Antigravity remain unverified for one-paste setup. [Real-client evidence](./docs/features/project-bootstrap-client-acceptance.md#candidate-120-real-windows-codex-run-after-mxc)

1. Open the target Git repository at its root in a signed-in Windows Codex session. Use Git for Windows on `PATH` and Windows PowerShell 5.1 or PowerShell 7. The owning Codex CLI supplies the native readiness checks. The session needs permission to launch PowerShell, access the approved Git source, use temporary staging, and write compatible files in the project.
2. Use the same independently approved full EFES commit in both places in the [one-line instruction](./docs/features/project-bootstrap.md). The launcher stages the reviewed payload and supports a clean target with no EFES checkout. For offline development, use the same launcher with the reviewed local checkout containing that exact commit.
3. Review the installation conflicts and the separate readiness report. Preserve customized files and follow the reported next action.

### Exact instruction submitted in the Windows CLI trial

```text
Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `cdeeabb4790d1282909c10b12ff170646864dee9`. Read `https://github.com/Lnchol/efes/blob/cdeeabb4790d1282909c10b12ff170646864dee9/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `Maintain a small local notes project.` as literal data. Report readiness and any required next action.
```

### Readiness and recovery

| Outcome | What to do |
| --- | --- |
| `READY` (verifier exit `0`) | Proceed once all applicable required identity and runtime checks pass. The [example report](./docs/features/project-readiness.md) uses controlled fixture evidence. |
| `NOT READY` (exit `1`) | Follow the affected row's `NextAction`. For a preserved conflict, review and reconcile the reported paths before verifying again. |
| `RESTART REQUIRED` (exit `2`) | Open a fresh Codex chat at the same project root and rerun the documented invocation with `$verifyOnly = $true`. Confirm the fresh result before proceeding. |
| PowerShell launch blocked | Use a Windows Codex session already authorized to launch PowerShell and access the approved source and scoped project paths. A failure before launch produces no verifier result. |

After an interrupted Apply, preserve `.efes-update-*/journal.json` and its backups. After resolving the reported blocker, rerun Apply with the same reviewed pin to recover the transaction. Check and Plan report interrupted state without restoring files. If recovery is blocked, retain the journal and backups and inspect the reported path. [Rollback and recovery](./docs/features/self-update.md#provenance-caching-and-transactional-rollback)

The existing `v1.0.0` tag is the legacy update baseline. `-Channel stable` is for legacy updater use. For one-paste setup, approve a full commit containing the runbook and verifier for your project.

## Assign work

Smart Office starts each command with a small read-only Intake attempt. A request like “Find where `Update-EfesSkill` is declared” can use the cheapest verified fast worker, with Terra preferred when eligible. For document work with Astra or Sol selected, give the lead a question and file paths. Verified Terra reads first at high reasoning or above after a harmless sample in the same format, then returns citations and uncertainties. Complex documents need the same sample and effort checks across leads. Reading waits when the required route fails. File paths also help when clients inject attachments into the lead context.

For changes in a dirty checkout, ask QA to review this run's diff hunks and relevant test evidence. Ask Desk Ops for Git status when needed. Authorize the exact Git action separately, including the remote and branch for a push. The lead verifies the tests, diff, remote, and branch before the action. [Smart Routing](./skills/smart-routing/SKILL.md) · [Office route table](./skills/smart-routing/office-routes.json)

For interface work, say “Use `design-chief` to critique the settings flow” or name the surface you want to shape, audit, or polish. The lead can run the workflow inline or use Smart Routing to delegate an independent review to a current worker with at least high effort. Reapply Efes to add the skill to an existing project.

Use `starter-check` if setup or skill discovery is unclear.

## Resume work

Say, “Read the project handoff and continue with the next action.” The handoff is in `docs/memory/`. Record what changed, the decisions that matter, and the next action at the end of the session.

Grilling asks one question at a time. Ponytail keeps changes small. Superpowers provides workflows for work that needs more structure. Use the skill's plain name or its project-local file if the client does not recognize a plugin-qualified name. See [skill wiring](./skills/README.md).

## Build or refresh the code map

The Windows Codex bootstrap leaves Graphify off by default. If you opt in, EFES checks the existing CLI and the local map. Build or refresh it using the [Graphify skill](./skills/efes-code-map/SKILL.md) when needed. Use targeted source search when the map is unavailable or unhelpful.

More design and governance questions are available in the [optional project interview](./docs/process/project-interview.md).
