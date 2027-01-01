# Progress archive

## 2026-12-22 - Paused efesmap rollout

The native Rust mapper is installed locally. EFES startup, private checkpoints, reversible skill updates and Head Ant discretion are in progress. Earlier PowerShell 7 suite and focused continuity checks passed. Recheck the latest changes in both shells. No downstream migration yet.

Resume from the local checkpoint at docs/memory/checkpoints/efesmap.md. Start with incorrect caller attribution after a function closes. Preserve the existing working tree and user-controlled model settings.

## 2026-12-18 - Disabled EVREN worker

Added the [EVREN text worker](../../archive/evren-worker/README.md) with scoped approval, short-window quota checks, and mocked request and billing safeguards. All 11 offline Rust tests, formatting and Clippy checks, and the PowerShell 7 EFES Core suite passed. No provider request ran.

Next step: Keep live use blocked pending verified provider terms, account-level no-paid controls, and a separately approved synthetic pilot.

## 2026-12-18 - Project skill selection

Added [project skill selection](../features/skill-selection.md) to Smart Routing and kept the shortlist in project context. Both PowerShell editions passed the default starter suite, including fresh and mid-project setup, repeat apply, stock routing upgrade, Founder routing, and Smart Office fixtures. The Codex startup preview showed identical skill metadata before and after the change. The live comparison was blocked at launch.

Next step: Keep the change local pending separate rollout approval. Live skill activation, Ant dispatch, and token usage remain unverified.

## 2026-12-18 - Rust defaults

Use Rust where feasible for new work in EFES and its project template. Keep existing host entry points. Publishing stays manual by default. No downstream rollout.

## 2026-12-15 - Smart Office

[ADR-0023](../architecture/adr/0023-smart-office.md) and the [routing skill](../../skills/smart-routing/SKILL.md) replace the stock effort and small-task defaults. Updated both matching native copies here. No downstream deployment. Windows Codex host metadata confirmed Terra high for Intake, Sol high for Assembly and Astra high for scoped QA. The quick read found the installer declaration. Sol preserved owner lines and an unrelated file in a disposable two-file exercise. QA found missing negative tests, now covered.

Focused Rules, Update, Upgrades and Safety passed. Full Test-Efes.ps1 passed on PowerShell 7.7 and Windows PowerShell 5.1. Both repeat installs had unchanged trees. Terra high Desk Ops ran only status and cached diff checks. Push was unauthorized and did not run. Media mismatch and mixed-client checks used synthetic inputs. No live media or other-client readiness claim.

Next step: Verify each new input format with a harmless sample before real reading. The prior v1 client acceptance gate remains separate.

## 2026-12-07 — Head Ants & Ants promoted to main EFES task solver

Audited the initial opt-in Ants design, resolved six structural defects/obstacles, and promoted **Head Ants** coordinating up to 2 **Ants** to EFES's unified main task solver while preserving Task 07's pinned `1.2.0` candidate (`cdeeabb4`), schema-1 manifests, and all EFES v1 acceptance gates.

Fixed: (1) eliminated split-brain routing in `skills/smart-routing/SKILL.md` by unifying `## Delegation` and opt-in Ants into `## Head Ants & Ants (main EFES task solver)` and updating YAML `description` for progressive disclosure; (2) replaced rigid two-knob verification with live host-control verification (`host-default (not exposed)` on Antigravity `invoke_subagent`) so single-control hosts do not deadlock lightweight read-only Ants; (3) added 5-stage wave execution (`Triage -> Recon -> Contract freeze -> Build -> Verify & integrate`), `<= 1` escalation ceiling per subtask, mandatory post-Ant scope audit, Reported-until-Verified evidence checks, and inline-by-default advisor integration; (4) embedded the compact brief and inline status ledger directly inside `skills/smart-routing/SKILL.md` for downstream installs; (5) aligned root `AGENTS.md`, `templates/project/AGENTS.md` (`codex-v1` rendered length `1,636` bytes < `1,700`), `docs/process/model-routing.md`, `README.md`, `HOW-TO-USE.md`, `skills/README.md`, [ADR-0020](../architecture/adr/0020-opt-in-ants-collaboration.md), and [ants-collaboration.md](../features/ants-collaboration.md); (6) registered pre-Ants `smart-routing` (`F0F7AB0A28041C8DBA16036385C054BE13725C0D2A28D363897CC332992D6151`) and `AGENTS.md` (`BDDABA9BB48959CD5BE754896E35DF12621F114F7DA636C33E92AD1D869DC704`, `F311E603B941F882B447BB66B523E75C69C90E289280D74001D7E1896140E59B`) stock hashes in `scripts/Apply-Efes.ps1` with fixtures `tests/fixtures/smart-routing-before-ants.md` and `tests/fixtures/project-rules-before-ants.md` and full assertions in `tests/Test-Efes.ps1`.

Verified full base suite and `BootstrapRegression` on both PowerShell 7 and Windows PowerShell 5.1 (`PWSH_EXIT_CODES=0,0`, `WINPS_EXIT_CODES=0,0`) plus relative markdown link check (`LINKS_OK`). `-WithEfesMap` omitted (efesmap scripts unchanged); Task 07 remains externally blocked on Windows Codex CLI sandbox policy and MSYS `0xC0000022`. Next step: review diff and commit when ready, or resolve the Task 07 Windows Codex blocker for `1.2.0` sign-off.

## 2026-12-07 — Windows shell fixed and Task 07 bootstrap blocked

Codex CLI 0.174.0 reported the Windows sandbox backend disabled. Verified MXC in a single process, then saved `windows.sandbox = "mxc"`. Fresh managed CLI and app-server probes ran PowerShell at the disposable project root with the approved profile and approval policy unchanged. The public Git probe matched the exact release pin after the disposable client omitted incomplete Git configuration entries for unrelated URLs. The config save changed its ACL descriptor and the exact prior descriptor could not be verified.

The real Windows Codex turn received the `1.2.0` one-liner once. The documented invocation hit a policy rejection. A modified diagnostic reached the local resolver, which failed when both Git builds' MSYS shell helpers were denied a Windows named-object operation. The target stayed Git-clean with no receipt. The next step is to review the marked launcher and nested local fetch before the next release-acceptance trial. See the [native run](../features/project-bootstrap-client-acceptance.md#candidate-120-real-windows-codex-run-after-mxc).

## 2026-12-07 — EFES 1.2.0 candidate verification

The `1.2.0` candidate is `cdeeabb4790d1282909c10b12ff170646864dee9`. The [four fixture invocations](../features/efes-v1-release-candidate.md#candidate-validation) exited `0` on both Windows PowerShell editions, with 12 BootstrapRegression groups and 32 full-suite groups per shell. The exact-pin offline install recorded release `1.2.0`, the same commit and ref, verified provenance, and a matching Smart Routing digest. Its Check returned `planned`.

GitHub initially returned 404 for the local SHA. The owner authorized a fast-forward of GitHub `main` to `cdeeabb4`. A public shallow fetch then resolved the descriptor, runbook, installer, and verifier. The initial Codex CLI 0.173.0 shell and proxy issues were recorded in the [candidate preflight](../features/project-bootstrap-client-acceptance.md#candidate-120-windows-preflight).

## 2026-12-06 — EFES v1 task 08 handoff (not ready)

Prepared the [release handoff](../features/efes-v1-release-candidate.md) for `14f34681b83ddca44c19183b1589be74308ebdd3` and updated onboarding and recovery guidance. The release plan is approved for `1.2.0`. `BootstrapRegression` and `All -WithEfesMap` exited `0` with 12 and 32 passing groups on each Windows PowerShell edition for the current pin. Next step is to prepare the final `1.2.0` pin and finish Task 07 in an authorized Windows Codex session before owner sign-off.

## 2026-12-06 — EFES v1 bootstrap task 07 (Windows execution blocked)

The owner pushed and approved `14f34681b83ddca44c19183b1589be74308ebdd3`. Submitted the exact one-liner once in native Windows Codex CLI 0.173.0 and verified the message and disposable project root in the stored chat. Codex fetched the pinned runbook and sources. The client policy blocked the bootstrap PowerShell process before it started. The project remained clean with no EFES receipt or rules. Readiness, restart, discovery, and the handoff workflow remain unverified. See the [redacted acceptance record](../features/project-bootstrap-client-acceptance.md#real-codex-run-after-the-push).

## 2026-12-06 — EFES v1 bootstrap task 07 (blocked)

Verified the Windows host, Codex CLI 0.173.0, and the passed Task 06 regression record. The published-intent one-liner could not run. Canonical `main` and `v1.0.0` lack the bootstrap runbook, and GitHub could not resolve either accepted Task 06 fixture pin. No target chat or installation ran. Resume with an independently approved canonical commit containing the tested bootstrap and verifier. See the [real-client acceptance record](../features/project-bootstrap-client-acceptance.md).

## 2026-12-06 — EFES v1 bootstrap task 06 passed

Moved the bootstrap permission probe to the first actual mutation or recovery. Reruns produced zero project writes and succeeded when file creation was denied. Rollback now removes empty directories recorded as new by the transaction. Recovery preserves user files and pre-existing folders and still reads older journals.

On PowerShell 7.7 and Windows PowerShell 5.1, the strict bootstrap gate passed 12 groups per shell, the base suite passed 27, and the native efesmap scope passed five. See the [fixed regression gate](../features/project-bootstrap-regression.md#fix-verification). EFES is ready for Task 07. Fresh-chat READY in real Codex remains unverified.

## 2026-12-06 — EFES v1 bootstrap task 06 (gate open)

Extended the Windows bootstrap fixtures with filesystem events, full file snapshots, a public `v1.0.0` offline upgrade, and a late receipt-write failure. Dry-run emitted zero project events. The offline upgrade preserved host file hashes and Git state. An interrupted journal blocked readiness and recovered the original file snapshot on Apply.

`BootstrapRegression` exited `1` on PowerShell 7.7 and Windows PowerShell 5.1. The unchanged Task 03 bootstrap created and deleted its root permission probe. Task 04 rollback restored all file bytes and removed the journal, but left 91 empty directories. The retry succeeded when the fixture permissions were restored. The base suite passed 27 groups on each shell. See the [dated matrix and reproducer](../features/project-bootstrap-regression.md).

## 2026-12-06 — EFES v1 bootstrap task 05

Added the read-only Windows Codex verification command and included its report in the pinned bootstrap. It checks release and component identities, native skill discovery, startup rules, and active-chat freshness. efesmap requires a bounded query that returns a source hit when the profile opts in. See the [probe and exit contract](../features/project-readiness.md).

`Test-Efes.ps1 -Scope All -WithEfesMap` passed all 31 checks on PowerShell 7.7 and Windows PowerShell 5.1. Controlled cases covered READY, identity mismatch, missing dependencies or sign-in, conflicts, failed probes, and restart. Native Codex 0.173.0 confirmed the fixture's root rules and 25 local skills. Native efesmap 0.9.125 returned a source hit for an exact node. The native report returned `RESTART REQUIRED` because the active chat was at a different root. READY after reopening and discovery in Claude Code and Antigravity remain unverified.

## 2026-12-06 — EFES v1 bootstrap task 04

Wired the `codex-v1` profile through the existing catalog, schema-1 receipt, and transaction. The bootstrap keeps efesmap off by default, selects Founder for eligible commercial projects, preserves explicit exclusions, and reports excluded files still on disk. A compact shared rules file omits automatic efesmap startup. See [the installed wiring map](../features/project-bootstrap.md#profile-and-installed-wiring).

The focused bootstrap fixtures and the full 24-check base suite passed on PowerShell 7 and Windows PowerShell 5.1. Seven customized or dirty files kept identical SHA-256 values across setup. Clean and customized repeats kept receipt bytes unchanged. The efesmap fixture verified opt-in probing and opt-out without removing existing files. Client discovery and real runtime behavior remain for task 05.

## 2026-12-06 — EFES v1 bootstrap task 03

Documented a single Windows Codex bootstrap command that stages the approved Git commit outside the target and invokes the existing pinned offline installer. The same command accepts an explicit reviewed local checkout. Apply probes actual project-root write access before recovery or durable mutation. See [the bootstrap runbook](../features/project-bootstrap.md).

The focused fixtures passed on PowerShell 7 and Windows PowerShell 5.1 from clean and existing target roots with spaces. They also verified actionable failure for unavailable or old pins, invalid root or profile, missing Git, unsupported client, and denied writes. Canonical-source acquisition used a disposable local Git fixture. The existing public `v1.0.0` predates the entry point. Live GitHub acquisition and client discovery remain unverified.

## 2026-12-06 — EFES v1 bootstrap task 02

Added approved commit resolution to `Apply-Efes.ps1` and disk identities to its update plan. Both persistent schemas stay at version 1. The existing catalog supplies expected file digests, and a pinned Check observes the actual project paths independently of the receipt. The approved offline path uses file-only Git transport and a fresh extraction. See [the pin and evidence contract](../features/self-update.md#approved-pin-and-component-evidence).

The full base suite passed 22 checks on both PowerShell 7 and Windows PowerShell 5.1. A separate local Check resolved the existing `v1.0.0` tag to `13000bb7a7e01636690656e60fe8a2cfece78f45`, matched both `grilling` copies, and detected the checkout's differing project rules. Real GitHub transport and client loading remain unverified. Next milestone task is one-instruction acquisition of a reviewed installer.

## 2026-12-06 — Bootstrap audit

Fixed read-only checks that rolled back interrupted updates, failed recovery that discarded backups, and partial skill upgrades when a companion path was blocked. Apply now serializes setup by project path, preserves damaged recovery state, and can retry a rolled-back fresh skill install. Plans report incompatible skill paths and the manifest tracks project profile and upstream changes.

The full suite with real efesmap passed on PowerShell 7 and Windows PowerShell 5.1. The updated collision fixture passed on both shells. A separate process verified that concurrent Check and Apply attempts leave the project untouched while the lock is held.

Six paired offline Windows runs measured median repeat setup at 1.98 seconds before and 0.81 seconds after. Fresh setup measured 1.99 and 1.96 seconds, with matching paths and SHA-256 values for all 245 installed files. See [self-update](../features/self-update.md) for recovery behavior.

## 2026-12-06 — Qwen4 continuation candidate

Tried the released `Qwen4-35B-A3B-FP8` on a free hosted demo with an invented coding task. It produced all four expected test values. The guarded local OpenCode loopback tests also passed with the exact ModelScope and Vercel Qwen4 request IDs. See the [Qwen4 follow-up](../features/quota-aware-cloud-continuation.md#qwen4-follow-up).

Next step is to verify a dedicated free Vercel account and restricted runtime for live Qwen4 tool calls. Automatic continuation remains disabled.

## 2026-12-06 — Quota continuation synthetic pilot

Verified the pinned Windows OpenCode `v2.4.5` archive and ran the two synthetic checkpoint cases against a loopback stub. Found default shell credential inheritance and verified a restricted test launcher that prevents it for the fixture command. Passed 30 offline decision cases and a concurrent forced-cancel check with zero remaining pilot processes. Read real native Codex and Antigravity quota windows. Antigravity updated itself to `1.5.25` and the fixture trust entry was removed. See the [source review and pilot results](../features/quota-aware-cloud-continuation.md#approved-pilot-results).

The candidate for the next live API check is now Qwen4. Native quota precision and freshness remain open.

## 2026-12-02 — Release EFES v1.0.0

Bumped `efes-release.json` to `1.0.0`, tagged `v1.0.0`, pushed `main` and `v1.0.0` to `origin` (`Lnchol/efes`), and published GitHub Release `v1.0.0` enabling `-Channel stable` self-update resolution.

Verified full dual-shell CI-equivalent regression suite (`pwsh -NoProfile -File ./tests/Test-Efes.ps1 -WithEfesMap` and `powershell.exe -NoProfile -File ./tests/Test-Efes.ps1` -> `DUAL_TEST_EXIT_CODES=0,0`).

Next step: Downstream projects can adopt or update to `v1.0.0` via `Apply-Efes.ps1 -Channel stable` (`-DryRun` to preview first).

## 2026-12-02 — Removed efesmap + Gemini semantic integration

Removed all Gemini semantic extraction code, scripts, config fields, docs, ADR, and tests from the efesmap integration (`Manage-GeminiSecret.ps1`, `docs/features/efesmap-gemini-integration.md`, `ADR-0020`, `docs/memory/project.json` `efesmap` block, and Gemini logic in `Update-CodeMap.ps1`, `Update-CodeMap.ps1`, `SKILL.md`, `Apply-Efes.ps1`, and `Test-Efes.ps1`). Kept local deterministic AST incremental indexing, Smart Version Control (`06028e5`), Founder skill, prior stock upgrade hashes, and `efesmap 0.9.125` starter-metadata exclusions (`.efes-update-*/`, `docs/efes/`, `docs/memory/project.json`).

Verified zero efesmap+Gemini references via `git grep`, rebuilt EFES's local AST code map (`Update-CodeMap.ps1 -Path . -Rebuild -Json` -> `Status=ready`, `6.11s`), and passed `pwsh -NoProfile -File ./tests/Test-Efes.ps1 -WithEfesMap` and `powershell.exe -NoProfile -File ./tests/Test-Efes.ps1 -Scope Safety` (`TEST_EXIT_CODES=0,0`).

Next step: Commit the cleanup when ready; efesmap remains strictly optional local deterministic AST only.

## 2026-12-02 — Smart Version Control and Self-Update

Extended `scripts/Apply-Efes.ps1` with `scripts/EfesUpdate.ps1`, `efes-release.json` (`schemaVersion: 1`, `version: 0.8.0`), and target-project `docs/efes/manifest.json` (`schemaVersion: 1`) so new and existing projects can inspect (`-DryRun` / `-Mode Check`) and safely update EFES from local or upstream Git refs (`-Channel stable|main`, `-Ref`, `-UpstreamUrl`, `-ExcludeComponents`, `-AllowBreaking`). Upstream fetches pin exact commit SHAs, cache declarative trees under `$env:TEMP/efes-upstream-cache/trees/<sha>/`, and never execute remote scripts. Added 7-state 3-way component diffing (`missing`, `outdated`, `current`, `locally_modified`, `incompatible`, `obsolete`, `unknown`, plus `excluded`), journaled backup/rollback transactions (`.efes-update-<guid>/`), post-apply smoke validation, and `-Scope Update` tests in `tests/Test-Efes.ps1` covering all 10 acceptance scenarios. Documented in `docs/features/self-update.md` and `ADR-0019`.

Verified full base starter suite in both `pwsh` and Windows PowerShell 5.1 (`powershell.exe`), link checks, and diff scope (exact results reported in session summary; `-WithEfesMap` omitted since efesmap scripts were unchanged).

Next step: Tag a `v0.8.0` release on `origin` when ready to enable `-Channel stable` resolution on GitHub; `-Channel main` and local checkout mode work immediately.

## 2026-12-02 — Incremental repository indexing

Added atomic, content-hash-tracked incremental indexing and clean-rebuild fallback for EFES's optional local efesmap code map: created `skills/efes-code-map/Update-CodeMap.ps1` (`[-Path] [-Rebuild] [-Json]`), expanded `skills/efes-code-map/Update-CodeMap.ps1` (SHA-256 file snapshots, add/modify/delete/rename diffing, `indexerVersion` + `configHash` tracking in `.efesmap/efes-index-state.json`, mandatory secret & generated-file exclusions, and `Repair-EfesInterruptedMapSwap`), updated `Query-CodeMap.ps1` (content-hash freshness with touch-only stability + legacy mtime fallback), updated `skills/efes-code-map/SKILL.md`, `.efesmapignore`, and `scripts/Apply-Efes.ps1` (expanded `.efesmapignore` seed, state ledger write on initial build, and stock `efes-code-map` companion upgrade hashes). Documented invalidation policy, rebuild command, and measured runtime in `docs/features/incremental-indexing.md`.

Measured on a 49-file EFES copy (`efesmap 0.9.120`): cold rebuild `4.510 s`, zero-change `noop` `0.539 s` (-88.0%, 0 reparsed), 1-file `incremental` `2.910 s` (1 reparsed / 48 unchanged), warm clean rebuild `2.932 s`. Verified full dual-shell `./tests/Test-Efes.ps1 -WithEfesMap` (`pwsh` + `powershell.exe`), link checks, and diff scope.

Next step: Use `Update-CodeMap.ps1` for atomic refreshes on projects that opt into a local code map, and `-Rebuild` whenever forcing a clean extract.

## 2026-12-02 — Founder skill (commercial product and synthetic user validation)

Added the native, optional `founder` skill (`skills/founder/SKILL.md`, `agents/openai.yaml` with `allow_implicit_invocation: false`, and 4 lazy-loaded reference modules: `marketing.md`, `synthetic-users.md`, `b2b-engineering.md`, `b2c-consumer.md`) plus sibling route table `skills/smart-routing/founder-routes.json` and `docs/memory/project.json` (`schemaVersion: 1`) project-intent gating. EFES itself declares `intent: "personal_internal"` and `founder.enabled: false`. Updated `skills/smart-routing/SKILL.md`, `templates/project/AGENTS.md` (+34 B startup delta), `scripts/Apply-Efes.ps1` (`-ProjectIntent`, `-DisableFounder`, upgrade SHA-256 hashes), `tests/Test-Efes.ps1` (`-Scope Founder` + pre-Founder upgrade fixtures), `docs/features/founder-skill.md` (worked B2B CMM & B2C EKIptv reports + measured byte overhead), `docs/architecture/adr/0018-founder-product-validation-skill.md`, `docs/memory/decisions.md`, `docs/memory/context.md`, `docs/process/project-interview.md`, `skills/README.md`, `docs/architecture/repo-map.md`, `docs/README.md`, and `AGENTS.md` §6.

Verified full base starter suite in `pwsh` and Founder slice in Windows PowerShell 5.1 (`powershell.exe`), link checks, and diff scope (exact results reported in session summary; `-WithEfesMap` omitted because efesmap code was unchanged).

Next step: Use `-ProjectIntent commercial_product` / `external_user_product` when applying EFES to CMM/MeasureMate or EKIptv; keep Founder off for EFES and unknown/personal projects.

## 2026-12-02 — efesmap evaluation for Codex and Claude Code

Consolidated the efesmap (`efesmapy==0.9.120`, `efesmap-Labs/efesmap`, Apache-2.0 with MIT `NOTICE`) evaluation for Codex and Claude Code in `docs/features/efesmap-client-evaluation.md` and updated `docs/memory/context.md` without modifying installer scripts, templates, or skills and without adding any mandatory dependency. Reused verified host checks and existing live trial artifacts (`eg-codex-4a6bbc`, `eg-claude-fb242e`) per `docs/process/efes-dev-policy.md`.

Measured live Codex (`codex-cli 0.146.0`, `gpt-5.6-sol`, `low` effort) across 4 completed ready-map pairs (`efes-preserve`, `click-defaults`): equal correctness (`4/4` vs `4/4` under sensitivity re-grade allowing `tests/test_commands.py`; `2/4` vs `3/4` under original strict scope; `0` regressions), but **+16.77% total tokens** (`3,374,292` vs `2,889,599`), **-4.64% uncached+output** (`219,220` vs `229,887`), **+6.41% agent wall time** (`702.512 s` vs `660.185 s`), and `20.668 s` local setup (`15.285 s` cold builds). Session 9 (`click-cleanup` r1 baseline) hit Codex account quota, leaving stale/absent pairs unrun. Live Claude Code (`2.1.216`) remains blocked on sign-in (`claude auth status` -> `loggedIn: false`, `0/8` sessions). Issued a **No-Go** recommendation for default rollout; efesmap stays strictly optional.

Verified `pwsh -NoProfile -File ./tests/Test-TokenBenchmark.ps1` (exit `0`, PASS), relative doc links/paths, and clean doc-only git diff. Omitted `Test-Efes.ps1` and live benchmark reruns (docs/memory-only change, per `docs/process/efes-dev-policy.md` Simple tier).

Next step: Revisit rollout only after full 8/8 paired Codex runs (post-quota reset) and authenticated 8/8 Claude Code runs demonstrate net total-token reduction at equal correctness, ideally on a larger multi-module repo or comparing `efesmap-mcp` vs CLI wrapper overhead.

## 2026-12-02 — EFES-only research-first development and evaluation budget

Added an EFES-repo-only development and evaluation budget policy in `docs/process/efes-dev-policy.md` with an explicit repository-marker scope guard (`scripts/Apply-Efes.ps1`, `templates/project/AGENTS.md`, `tests/Test-Efes.ps1`) so downstream projects (including CMM and EKIptv) never inherit it. Wired references only in root `AGENTS.md` (§6, §9), `docs/process/automation.md`, `docs/architecture/repo-map.md`, and `docs/README.md`; left `templates/project/`, `scripts/Apply-Efes.ps1`, and all `skills/` untouched. Added `-Scope All|Core|Design|Upgrades|Rules|Safety|efesmap` and downstream-isolation assertions to `tests/Test-Efes.ps1`.

Verified in one batched Windows PowerShell session: `./tests/Test-Efes.ps1 -Scope Core` exited `0` in `3.21s` (2 `Apply-Efes.ps1` calls; downstream isolation verified) and default `./tests/Test-Efes.ps1` exited `0` in `35.38s` (19/19 base PASS, 28 `Apply-Efes.ps1` calls — 90.9% wall-time reduction / 26 avoided installer runs for focused `Core` checks). Omitted `-WithEfesMap` and local `pwsh` rerun because efesmap and installer scripts were unchanged (CI enforces dual-shell matrix). Startup files: `AGENTS.md` 5,375 B, `context.md` 1,707 B.

Next step: Use `-Scope` for routine EFES changes and reserve full dual-shell / `-WithEfesMap` / benchmark runs for critical changes or explicit milestones.

## 2026-12-02 — Quality-first design workflow

Made clarity, accessibility, and professional finish the design acceptance criteria. Smart Routing and Design Chief now call for the context and targeted review passes needed to resolve material issues. The earlier pilot remains operational evidence. Reapplying the starter upgrades the exact previous stock routing and Chief skills and preserves custom advisor content.

Verified 23/23 starter scenarios with real efesmap in PowerShell 7 and Windows PowerShell 5.1. On the next design task, verify the delivered flow against its brief and rendered evidence.

## 2026-12-02 — Design Chief and Advisor Smart Routing

Added the shared design route table, inline project trigger, and scoped pinned Impeccable, Anthropic, and Remotion bundles. Setup upgrades recognized stock rules with or without the map helper and preserves project-owned skills. Both PowerShell editions passed 22/22 scenarios with efesmap. Codex discovered four enabled local design skills.

The initial four-run design and QA pilot passed the independent host browser and file-scope checks. Uncached input plus output increased 17.1% across two pairs. The original design run skipped Frontend Design. A targeted follow-up after clarifying role loading opened all three applicable design skills and passed the independent Edge checks at both widths. The CLI sandbox blocked browser startup and host verification supplied the screenshots. See the [feature spec and pilot](../features/design-advisor-routing.md).

The paired pilot data is available for operational comparisons.

## 2026-12-01 — Fix CI exit code and Node 24 checkout action

Fixed a CI failure in `tests/Test-Efes.ps1` where the expected corrupt-Git-index test left `$global:LASTEXITCODE = 128`, causing GitHub Actions' dot-sourced `pwsh` runner to exit non-zero after all 15 base tests passed. Reset `$global:LASTEXITCODE = 0` after the expected failure and before clean exit, and updated `.github/workflows/ci.yml` from `actions/checkout@v4` (deprecated Node 20) to `actions/checkout@v6` (`node24`).

Verified dot-sourced CI simulation (`pwsh` and `powershell`, exit `0`, 15/15 PASS) and full `-WithEfesMap` suite (`pwsh` and `powershell`, exit `0`, 19/19 PASS).

Next step: Push to re-verify green GitHub Actions CI, then run the multi-repo Token-Cost and Correctness Benchmark.

## 2026-12-01 — Update vendored skills from GitHub

Checked all EFES skills with GitHub upstream sources: updated `skills/ponytail/SKILL.md` to `DietrichGebert/ponytail` `v5.3.3` (`7801d061243d7b753bad0e0b3c057cd250b11755`) and `skills/caveman/SKILL.md` to `JuliusBrussee/caveman` `v5.1.0` (`35c0b3066f039a5e49f07faec2585270da15e37f`), preserving Efes customizations (`ADR-0003` test-first override, provider-independence exception, `AGENTS.md §0` repo-file boundary) with zero new permissions or dependencies. Skipped `skills/superpowers/` (already at latest `v7.0.2`, `22f0b463`), `skills/design-chief/` (upstream `pbakaus/impeccable` diff only touched out-of-scope `.impeccable/critique/` CLI persistence), and all 15 Efes-owned local skills.

Verified frontmatter/customization invariants and ran `./tests/Test-Efes.ps1 -WithEfesMap` in both Windows PowerShell 5.1 and PowerShell 7 (19/19 PASS each).

Next step: Run the multi-repo Token-Cost and Correctness Benchmark across unmapped and larger repositories.

## 2026-12-01 — Efficient codebase navigation skill

Added the reusable, index-optional [efficient-codebase-navigation](../../skills/efficient-codebase-navigation/SKILL.md) skill (orient via repo map/checkpoint -> 1-shot index probe with immediate stale/denial fallback -> targeted search with exclusions -> bounded line-range reads -> narrow-then-full tests and reference reuse). Wired it into `scripts/Apply-Efes.ps1`, `tests/Test-Efes.ps1`, `skills/README.md`, and `docs/architecture/repo-map.md`, and documented installation, worked example, and comparison results in [efficient-codebase-navigation.md](../features/efficient-codebase-navigation.md).

All 19 starter scenarios passed with `-WithEfesMap` in both Windows PowerShell 5.1 (`powershell`) and PowerShell 7 (`pwsh`). A live paired A/B Codex pilot (`gpt-5.6-sol`, `low` effort) showed -22.8% total tokens (`146,080` vs `189,252`) and 1-shot stale-index fallback on `T2-StaleFallback` with 0 decoy reads, while `T1-LocateEdit` used +8.7% total tokens (`690,439` vs `634,958`) because the `nav-skill` arm also added a regression assertion in `tests/Test-Efes.ps1`.

Next step: Run the multi-repo Token-Cost and Correctness Benchmark across unmapped and larger repositories.

## 2026-12-01 — General context management and handoff

Extended `skills/wrap-session/SKILL.md` and `docs/process/ai-session-protocol.md` into a general-purpose handoff and task-checkpoint capability without adding a new skill slot or per-turn model calls. Added local, gitignored, versioned task checkpoints (`docs/memory/checkpoints/<task-slug>.md`, `schema_version: 1`, target <= 2,500 bytes) with a `git check-ignore` safety guard, 4-step stale-revision and path verification on resume, verified-vs-reported separation, and delete-on-completion cleanup. Updated `.gitignore`, `scripts/Apply-Efes.ps1` (`.gitignore` seed + `wrap-session` upgrade hash), `tests/Test-Efes.ps1` (+ `tests/fixtures/wrap-session-before-checkpoints.md`), `docs/architecture/repo-map.md`, `skills/README.md`, and `docs/features/context-handoff.md`.

All 19 starter scenarios passed with `-WithEfesMap` in both Windows PowerShell 5.1 (`powershell`) and PowerShell 7 (`pwsh`). A live 3-arm Codex (`gpt-5.6-sol`, `low` effort) resume check confirmed a 1,773-byte checkpoint cut fresh-resume tokens by 21.3% total / 30.5% uncached+output vs no checkpoint while preserving blockers and verified-vs-reported splits, and detected a stale revision (`ff4ed29` vs `2847534`) via git diff.

Next step: Coordinate with the upcoming efficient-codebase-navigation skill and broader multi-task token benchmark.

## 2026-12-01 — Compact AGENTS.md and repository map

Compacted root `AGENTS.md` from 118 lines (6,809 bytes) to 72 lines (5,071 bytes) while preserving sections `## 0.`–`## 11.`, `### NEVER`, security pointers, Design Chief and high-effort routing rules, and efesmap-first fallback guidance. Added a lightweight on-demand [repository map](../architecture/repo-map.md) (47 lines, 3,847 bytes) covering verified entry points, key symbols, module boundaries, routine-discovery exclusions, and map maintenance rules, and indexed it in `docs/README.md`. Recorded before/after file-byte baselines and a 3-lookup verification sample in [startup-context.md](../features/startup-context.md).

Verified zero broken links/paths, unchanged thin wrappers (`CLAUDE.md`, `GEMINI.md`, `README.txt`), and all starter scenarios passing with `-WithEfesMap` in Windows PowerShell 5.1 and user-verified PowerShell 7 (`pwsh`).

Next step: Coordinate with the upcoming codebase-navigation skill and measure live LLM token usage in the benchmark.

## 2026-12-01 — Impeccable Design Chief

Efes installs the local `design-chief` skill and routes substantial interface design and independent UI reviews through Smart Routing. Every delegated assignment requires the newest eligible model generation for the assignment and at least high reasoning effort. The design workflow also runs inline. Upgrades replace recognized Efes routing skills and preserve customized skills.

All 18 starter scenarios passed with efesmap on PowerShell 7 and 5.1. Codex app-server and Antigravity ACP discovered both skills. Claude Code was signed out, so verification there covered installed files only. Reapplying Efes to this checkout upgraded both known Smart Routing copies without conflicts, then ran without changes. The local code map was refreshed.

Next step: Verify Claude Code skill discovery after sign-in when needed. The efesmap token benchmark remains open.

## 2026-11-30 — Ponytail audit

Efes now stops before writing when Git cannot verify the index and preserves removed files at reserved skill, parent, and graph paths. Setup activates the query rule after a compatible helper exists and checks that Claude imports a real shared rule file. Equivalent Markdown line endings and native imports are preserved.

Setup and querying share map metadata checks. Queries reject linked source paths and emit complete references within the output cap. The rules use targeted search for the rest of a session after a denied query.

All 17 starter checks passed with real efesmap on PowerShell 5.1 and 7. Reapplying Efes to this checkout produced no changes or conflicts, and the installed query returned a verified source reference.

Next step: Measure end-to-end savings in a client session that can run the query.

## 2026-11-30 — efesmap startup and shorter handoff

Efes offers standalone efesmap installation with consent, adds compatible startup rules, uses bounded project-local queries, and reuses source references for worker briefs. The Windows PowerShell 5.1 and PowerShell 7 starter suites pass with efesmap. Upgrade checks covered both published starters.

Codex policy blocked efesmap queries in the pilot. Attempts and fallback used 92.3% more tokens across three comparable tasks. Successful-query savings remain unverified and the rollout stays local. Antigravity discovered the rule, and its headless permissions blocked the command. Claude Code needs a fresh sign-in for live verification. retired legacy map doc

The startup handoff now keeps current context and progress in the required read set. Completed entries are archived and decisions are loaded when relevant. [Startup context spec](../features/startup-context.md)

Next step: Reduce extra discovery tool calls before repeating the rollout benchmark.

## 2026-12-12 — Terra reads documents before Astra or Sol

Removed the experimental usage gateway and adapter. Updated [Smart Routing](../../skills/smart-routing/SKILL.md), both local native bundles, starter rules and stock upgrades. The default `tests/Test-Efes.ps1` suite passed on PowerShell 7.7 and Windows PowerShell 5.1. Host metadata confirmed Terra at high reasoning for an initial text sample and a separate file handoff. The citations, measured value and missing reading matched the synthetic source.

Refreshed the local efesmap index incrementally and confirmed that the query for `Update-EfesSkill` matches its definition in `scripts/Apply-Efes.ps1`. Generated files remain local.

Next step: Verify any new input form, including rendered pages, on a harmless sample before sharing real documents. Client-injected attachments may already be visible to the lead.

## 2026-12-10 — Verified PDF routing in the EFES source

Restored the high reasoning floor for all Ants and reserved lighter models for bounded, sample-verified PDF work. Updated the canonical skill, starter rules, and [ADR-0021](../architecture/adr/0021-verified-pdf-routing.md). Added exact prior stock hashes and regression fixtures so future authorized updates can replace the prior stock rules and skill while preserving custom copies. Both Windows PowerShell editions passed the new fresh-install and stock-upgrade checks. Existing managed copies and downstream projects were left in place.

## 2026-11-26 — Current subagent routing and starter fixes

Made Smart Routing the default for new projects and the Efes lead. It checks the actual role and context mode, current model availability, supported effort, and required access before delegation. Updated Grilling, Wrap Session, and Code Map. Added a short Starter Check that reuses the existing suite.

A current Codex worker accepted an explicit `gpt-6.2-sol` / `high` request for a read-only bug audit. Fixed the non-Git probe on Windows PowerShell 5.1, staged-rename protection, and malformed efesmap node status. Nine regression scenarios passed on PowerShell 5.1 and 7 with installed efesmap. Codex listed the five changed skills in repo scope. Reapplying Efes to this checkout preserved the existing map and reported no conflicts.

Next step: verify another client's live worker controls when available. See [ADR-0011](../architecture/adr/0011-session-verified-routing.md).

## 2026-11-26 — Prompt-driven project starter

Implemented project-local setup for new and existing folders. EFES.md starts
from a prompt and defers questions until they affect the next action. The
PowerShell helper adds a shared handoff and native copies of Grilling,
Ponytail, Superpowers v7.0.2, and Efes's efesmap skill. Setup preserves
existing rules, notes, and skill bundles. The map builds locally when possible.

Verification on Windows: six setup scenarios passed, including repeat
application, conflicts, linked paths, tracked deletions, pending-map recovery, and
efesmap refresh/query. Codex listed the project skills and read the handoff.
Antigravity CLI expanded the project efesmap and Superpowers skills. Claude Code's local files
matched the source, and an expired OAuth session blocked its live check.
Applying Efes to this checkout installed the native bundles and built a map.

Next step: run the Claude Code startup check in a fresh test project after
authentication is restored. See [ADR-0010](../architecture/adr/0010-project-local-starter.md).

## 2026-10-04 — Adaptive task model, effort and delegation policy

Implemented the user-requested portable policy in AGENTS.md section 10 and
`docs/process/model-routing.md`. The lead assesses intent, scope, complexity,
uncertainty, consequence and independent ownership before selecting verified
worker settings. Personal Codex defaults use Sol/Astra with adaptive effort;
explicit settings win, unknown support/capacity blocks dispatch, and main-chat
settings remain user controlled. Removed model/effort pins and mandatory relay
wording from both four-role sets; Codex now registers their config_file paths.
Updated both EFES generation modes, specialization, usage docs, Unreleased
changelog, spec and ADR-0009. No Modus/Laya service or weights were copied in.

Validation: five Codex TOMLs and four Claude frontmatters parsed; registration
paths, access, project orientation, matching descriptions, relative links and
both bootstrap-mode instructions passed structural checks. Normal Git diff
whitespace check passed. The corresponding CMM implementation passed 83 tests,
lint/format/types and 16 fresh offline MCP route scenarios plus feature endpoint;
those are integration evidence for that implementation, not live Efes dispatch.
Root reviewed the exact Efes diff against the spec and repository invariants.
Independent post-implementation review and live worker dispatch were unavailable
after the subagent account limit. No accuracy, optimality or savings claim is made.
Template placeholders remain intentional; no project interview/scaffold ran.
The implementation pass made no install, hosted inference or remote mutation.
The user explicitly authorized committing and pushing Efes on 2026-10-04;
the publication task verifies the exact staged scope and remote commit in chat.

Next step: exercise one fresh and one copied bootstrap with
the intended tool/version and verified model inventory; document observed worker
settings before making routing-quality or cost claims.

## 2026-07-21 — Made the repo public and safe to share

- Made the GitHub repo public. Tried two copy mechanisms before landing on
  the final one: (1) `gh repo create --template` — rejected, forces the
  copier to create their own GitHub repo; (2) `git clone` into a named
  folder + strip `.git` — rejected, still forces a placeholder folder name
  instead of using the folder the copier is already in. Landed on: `cd`
  into your project folder, then `curl -sL
  https://github.com/Lnchol/efes/tarball/main | tar xz --strip-components=1`
  — drops the files straight into the current folder, leaves any existing
  files alone, no `.git`, no account/repo needed. Verified against both an
  empty folder and one with a pre-existing file. Turned the GitHub template
  flag back off. Documented in `README.md` and `HOW-TO-USE.md`.
- `LICENSE` now explicitly permits anyone given access to the repo to use,
  copy, modify, and build on it for their own projects — closes the gap
  where sharing it didn't actually grant permission to use it.
  ([ADR-0008](../architecture/adr/0008-harden-for-sharing.md))
- Removed the enforced general-manager model default (`.claude/settings.json`
  deleted, `.codex/config.toml`'s `model =` commented out) — a hard-coded
  Fable 5 / flagship pin could error for someone without access to that
  model. `AGENTS.md` §10 and `EFES.md` §2F now frame it as a recommendation.
- Rewrote `HOW-TO-USE.md` in plainer language per request.
- **Open:** commit history still shows the real email
  `efekosan09@outlook.com` (now public) — offered to rewrite it to a GitHub
  no-reply address; needs explicit go-ahead since it requires a force-push.
- **Next step:** fork this repo for the first real project and run the
  `EFES.md` interview.

## 2026-07-21 — Added 5 skills, wired the full skill roster

- Added `spec-feature`, `provider-audit`, `module-boundary-check`,
  `commit-msg`, `specialize-agents` to `skills/` — chosen to operationalize
  golden rules that had no ritual yet (spec-before-code, provider
  independence, module boundaries, commit convention) plus a ritual for
  re-specializing the 4 agent files after initial bootstrap.
- Symlinked **all 12** skills into `.claude/skills/` — the previous 7
  built-ins were documented as "ships pre-wired" but the symlinks had never
  actually been created in this fork; fixed while adding the new 5 so the
  claim in `skills/README.md` is now true on disk.
- Updated `AGENTS.md` §8 and `skills/README.md` with the 5 new entries.
- **Next step:** fork this repo for the first real project and run the
  `EFES.md` interview.

## 2026-07-20 — Personalized as Efes (v0.6.0)

- Established the project identity as Efes across every file (`EFES.md`,
  `AGENTS.md`, `README.md`, `README.txt`, `SECURITY.md`, `docs/`, `skills/`,
  `.github/workflows/ci.yml`, historical ADRs, `CHANGELOG.md`) — no earlier
  terminology left anywhere. Added a proprietary `LICENSE` (owner: Efe).
- Vendored a fixed 4-role agent delegation roster — `code-explorer` →
  `fast-task-executor` / `hard-task-specialist` → `validation-runner` — as
  generic templates in `.claude/agents/*.md` and `.codex/agents/*.toml`,
  each with a `{{...}}` project-orientation block for a future bootstrap to
  fill in. General manager is the top-level session itself (no 5th
  orchestrator agent), defaulted to Fable 5 for Claude Code
  (`.claude/settings.json`) and a placeholder flagship model for Codex
  (`.codex/config.toml`). `AGENTS.md` §10 documents the roster; `EFES.md`
  §0.1/§2F/§4/§6 updated so the interview specializes (never recreates)
  these files. See ADR-0006 and ADR-0007.
- Added `GEMINI.md` (thin wrapper, ships by default); documented that Codex
  CLI reads `AGENTS.md` natively (no wrapper needed); dropped Cursor from
  the default tool roster (add back on demand if it comes into use).
- Deliberately left `AGENTS.md` §§1/4/5/6 (identity, stack, repo map,
  commands) as `{{...}}` — no concrete project exists yet.
- **Next step:** fork this repo for the first real project and run the
  `EFES.md` interview — it will fill the remaining `{{...}}` placeholders
  and specialize the 4 agent files for that project's actual domain/stack.


## 2026-07-12 — Cursor ships by default (v0.5.0)

- Added `.cursor/rules/000-start-here.mdc` to the skeleton: alwaysApply pure
  pointer (read order, always-on `ponytail`/`caveman`, end-of-session checklist
  pointer — no duplicated rule content). Claude Code and Cursor now both ship
  wired by default; Codex/Copilot/Gemini stay on-demand.
- Synced every place that stated the old on-demand-only policy: `AGENTS.md` §7,
  `EFES.md` §1 tree + §4 + §F wiring, `skills/README.md` §Wiring,
  `README.md` §Works with. Bumped skeleton to **v0.5.0**.
- Swept the skeleton for other "resets on fork" gaps: everything else is
  covered (README\* replaced by Mode B, memory templated/guarded, EFES.md
  deleted, CHANGELOG keep-or-delete, ADRs/skills inherited) — the one hole was
  **`LICENSE`** (no placeholder → invisible to the guard). Interview §A now
  asks license + owner; Mode B step 3 rewrites it.
- Clarified the fork memory question: §6 step 1 now says forks **reset
  `progress.md`** (skeleton maintenance entries are upstream history;
  `CHANGELOG.md` carries it) while `decisions.md` keeps the inherited
  skeleton-decision lines. Interview §F now suggests Serena-style
  code-navigation MCP (post-scaffold) and stack-idiom pre-commit hooks
  (husky / `pre-commit`) — recommendations only; both are per-project installs,
  nothing to install in the skeleton itself.
- **Next step:** run the Efes interview to fill `{{...}}`, or revisit issue
  templates/CODEOWNERS if/when a second contributor joins.

## 2026-07-11 — Governance hardening after full-skeleton audit

- Audited all 39 files. Verdict: session-start read set is ~3k tokens (net
  saving vs re-discovery); real risks were unbounded `progress.md` growth,
  wrapper drift, and skills not being natively discovered by tools. Recorded in
  [ADR-0005](../architecture/adr/0005-governance-hardening.md); skeleton is now
  **v0.4.0** (see `CHANGELOG.md`).
- Fixed drift: `CLAUDE.md` + `README.txt` were missing the test rule;
  `README.md` trees omitted `skills/` and `.github/`; the session ritual was
  copied verbatim in three places — `ai-session-protocol.md` is now canonical,
  `wrap-session` and `AGENTS.md` §2 point to it. `README.txt` slimmed to a pure
  pointer.
- New guards: `progress.md` rotation rule (>10 entries → archive all but newest
  5), wrapper re-sync step in the end-of-session checklist, prompt-cache
  stability rule for `AGENTS.md`, placeholder `grep '{{'` check + commented CI
  step, `EFES.md` deletion added to the §6 bootstrap ritual.
- New files: `CHANGELOG.md` (skeleton versioning for forks), root `SECURITY.md`
  pointer, ADR-0005. `.claude/settings.local.json` added to `.gitignore`.
- Skill wiring: interview §F + `skills/README.md` §Wiring now generate native
  per-tool discovery (Claude Code `.claude/skills/` symlinks, Cursor rule
  pointer) so skill bodies load lazily; `automation.md` gained a cost-hygiene
  section (model routing, sub-agent fan-out).
- **Next step:** run the Efes interview to fill `{{...}}`, or revisit issue
  templates/CODEOWNERS if/when a second contributor joins.

## 2026-07-11 — Vendor ponytail + caveman skills (less code, fewer tokens)

- Vendored two MIT upstreams as always-on built-in skills, distilled to their
  rulesets (no hooks/plugins): `skills/ponytail/` (the "does this need to
  exist" ladder — YAGNI → reuse → stdlib → native → dep → one line → minimum)
  and `skills/caveman/` (terse chat output, ~65% fewer output tokens; never
  compresses repo files). Recorded in
  [ADR-0004](../architecture/adr/0004-vendor-ponytail-caveman-skills.md).
- Reconciled with existing governance instead of copying blindly: ponytail's
  minimal self-check rule is overridden by test-first (ADR-0003); its
  no-single-impl-abstraction rule yields to provider independence; caveman got
  a hard repository-file boundary; wenyan levels trimmed.
- No existing rules turned out redundant — division of labor documented:
  `clean-code` = shape of code, `ponytail` = amount of code, `caveman` = chat
  output. Cross-references added in `clean-code`.
- Updated the skill lists in `AGENTS.md` §8, `EFES.md` §1 tree + interview
  §F (also added the previously missing `write-tests` there), `skills/README.md`.
- Evaluated and rejected context-compression proxies (Headroom): machine-level,
  ~15–20% realistic gain for coding agents, provider-cache/quality risk —
  rationale in ADR-0004.
- **Next step:** run the Efes interview to fill `{{...}}`, or revisit issue
  templates/CODEOWNERS if/when a second contributor joins.

## 2026-06-19 — Close governance gaps (security, logging, PR template, CI doc)

- Added `docs/process/security.md` (secrets, authz, input, dependency/supply-chain
  hygiene, vuln disclosure) and a **Logging & observability** section in
  `conventions.md` (structured logs, levels, no secrets/PII in logs, correlation).
- Added `.github/pull_request_template.md` with the DoD checklist embedded (user
  reviews even solo, so PRs are kept).
- Fixed `automation.md` doc drift: it claimed CI runs on push/PR while `ci.yml` is
  `workflow_dispatch`-only — now states the template runs on dispatch and you
  switch the trigger when commands are filled (no CI trigger added per decision).
- Added a stack-agnostic **performance/SLO** question to the interview
  (EFES §D); fixed a duplicate `workflow.md` line in the §1 tree.
- Added `skills/write-tests/` so the test-first discipline has a ritual; wired
  `security.md` into `docs/README.md`, the DoD, and EFES §1/§4.
- Deliberately skipped (per decision): CI auto-trigger, CHANGELOG (progress.md
  covers it pre-release), data-layer process doc (DB+migration questions suffice),
  `.env.example` (created per project), slash commands (agent-agnostic).
- **Next step:** run the Efes interview to fill `{{...}}`, or revisit issue
  templates/CODEOWNERS if/when a second contributor joins.

## 2026-06-19 — Bake test-first discipline into the skeleton

- Testing was implicit (a CI slot + a DoD checkbox + a placeholder) and read as
  optional. Made it first-class across the governance: `AGENTS.md` golden rule +
  NEVER, `EFES.md` interview §F + standards §5 + NEVER, the `workflow.md` loop
  (`READ → SPEC → TEST → PLAN → BUILD → VERIFY → RECORD → COMMIT`) and its
  invariants, `definition-of-done.md`, and a real `conventions.md` §Testing.
- Recorded the decision in [ADR-0003](../architecture/adr/0003-test-first-discipline.md)
  (refines the spec-lane loop from ADR-0002); runner stays a stack choice.
- **Next step:** consider a `skills/write-tests/` skill and adding `push`/`pull_request`
  triggers to `ci.yml`; otherwise run the Efes interview to fill `{{...}}`.

## {{DATE}} — Phase 0: governance foundation

- Assembled the skeleton: `AGENTS.md`, `CLAUDE.md`, `README.txt`, the
  `docs/` tree, the memory bank, the `skills/` tree, CI scaffold, and
  ADR-0001/0002 are in place.
- Workflow is **two-lane** (strict vibe + spec); vibe is the pre-alpha default.
- **Next step:** run the Efes interview (`EFES.md`) to fill the `{{...}}`
  placeholders, choose the default lane + which skills to seed + MCP/CI, and
  generate the project-specific docs, then start Phase 1 (scaffold).
