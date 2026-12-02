# Progress

[Completed sessions](./progress-archive.md)

## 2026-12-02 — EFES-only research-first development and evaluation budget

Added an EFES-repo-only development and evaluation budget policy in `docs/process/efes-dev-policy.md` with an explicit repository-marker scope guard (`scripts/Apply-Efes.ps1`, `templates/project/AGENTS.md`, `tests/Test-Efes.ps1`) so downstream projects (including CMM and EKIptv) never inherit it. Wired references only in root `AGENTS.md` (§6, §9), `docs/process/automation.md`, `docs/architecture/repo-map.md`, and `docs/README.md`; left `templates/project/`, `scripts/Apply-Efes.ps1`, and all `skills/` untouched. Added `-Scope All|Core|Design|Upgrades|Rules|Safety|Graphify` and downstream-isolation assertions to `tests/Test-Efes.ps1`.

Verified in one batched Windows PowerShell session: `./tests/Test-Efes.ps1 -Scope Core` exited `0` in `3.21s` (2 `Apply-Efes.ps1` calls; downstream isolation verified) and default `./tests/Test-Efes.ps1` exited `0` in `35.38s` (19/19 base PASS, 28 `Apply-Efes.ps1` calls — 90.9% wall-time reduction / 26 avoided installer runs for focused `Core` checks). Omitted `-WithGraphify` and local `pwsh` rerun because Graphify and installer scripts were unchanged (CI enforces dual-shell matrix). Startup files: `AGENTS.md` 5,375 B, `context.md` 1,707 B.

Next step: Use `-Scope` for routine EFES changes and reserve full dual-shell / `-WithGraphify` / benchmark runs for critical changes or explicit milestones.

## 2026-12-02 — Quality-first design workflow

Made clarity, accessibility, and professional finish the design acceptance criteria. Smart Routing and Design Chief now call for the context and targeted review passes needed to resolve material issues. The earlier pilot remains operational evidence. Reapplying the starter upgrades the exact previous stock routing and Chief skills and preserves custom advisor content.

Verified 23/23 starter scenarios with real Graphify in PowerShell 7 and Windows PowerShell 5.1. On the next design task, verify the delivered flow against its brief and rendered evidence.

## 2026-12-02 — Design Chief and Advisor Smart Routing

Added the shared design route table, inline project trigger, and scoped pinned Impeccable, Anthropic, and Remotion bundles. Setup upgrades recognized stock rules with or without the map helper and preserves project-owned skills. Both PowerShell editions passed 22/22 scenarios with Graphify. Codex discovered four enabled local design skills.

The initial four-run design and QA pilot passed the independent host browser and file-scope checks. Uncached input plus output increased 17.1% across two pairs. The original design run skipped Frontend Design. A targeted follow-up after clarifying role loading opened all three applicable design skills and passed the independent Edge checks at both widths. The CLI sandbox blocked browser startup and host verification supplied the screenshots. See the [feature spec and pilot](../features/design-advisor-routing.md).

The paired pilot data is available for operational comparisons.

## 2026-12-01 — Fix CI exit code and Node 24 checkout action

Fixed a CI failure in `tests/Test-Efes.ps1` where the expected corrupt-Git-index test left `$global:LASTEXITCODE = 128`, causing GitHub Actions' dot-sourced `pwsh` runner to exit non-zero after all 15 base tests passed. Reset `$global:LASTEXITCODE = 0` after the expected failure and before clean exit, and updated `.github/workflows/ci.yml` from `actions/checkout@v4` (deprecated Node 20) to `actions/checkout@v6` (`node24`).

Verified dot-sourced CI simulation (`pwsh` and `powershell`, exit `0`, 15/15 PASS) and full `-WithGraphify` suite (`pwsh` and `powershell`, exit `0`, 19/19 PASS).

Next step: Push to re-verify green GitHub Actions CI, then run the multi-repo Token-Cost and Correctness Benchmark.

## 2026-12-01 — Update vendored skills from GitHub

Checked all EFES skills with GitHub upstream sources: updated `skills/ponytail/SKILL.md` to `DietrichGebert/ponytail` `v5.3.3` (`7801d061243d7b753bad0e0b3c057cd250b11755`) and `skills/caveman/SKILL.md` to `JuliusBrussee/caveman` `v5.1.0` (`35c0b3066f039a5e49f07faec2585270da15e37f`), preserving Efes customizations (`ADR-0003` test-first override, provider-independence exception, `AGENTS.md §0` repo-file boundary) with zero new permissions or dependencies. Skipped `skills/superpowers/` (already at latest `v7.0.2`, `22f0b463`), `skills/design-chief/` (upstream `pbakaus/impeccable` diff only touched out-of-scope `.impeccable/critique/` CLI persistence), and all 15 Efes-owned local skills.

Verified frontmatter/customization invariants and ran `./tests/Test-Efes.ps1 -WithGraphify` in both Windows PowerShell 5.1 and PowerShell 7 (19/19 PASS each).

Next step: Run the multi-repo Token-Cost and Correctness Benchmark across unmapped and larger repositories.

## 2026-12-01 — Efficient codebase navigation skill

Added the reusable, index-optional [efficient-codebase-navigation](../../skills/efficient-codebase-navigation/SKILL.md) skill (orient via repo map/checkpoint -> 1-shot index probe with immediate stale/denial fallback -> targeted search with exclusions -> bounded line-range reads -> narrow-then-full tests and reference reuse). Wired it into `scripts/Apply-Efes.ps1`, `tests/Test-Efes.ps1`, `skills/README.md`, and `docs/architecture/repo-map.md`, and documented installation, worked example, and comparison results in [efficient-codebase-navigation.md](../features/efficient-codebase-navigation.md).

All 19 starter scenarios passed with `-WithGraphify` in both Windows PowerShell 5.1 (`powershell`) and PowerShell 7 (`pwsh`). A live paired A/B Codex pilot (`gpt-5.6-sol`, `low` effort) showed -22.8% total tokens (`146,080` vs `189,252`) and 1-shot stale-index fallback on `T2-StaleFallback` with 0 decoy reads, while `T1-LocateEdit` used +8.7% total tokens (`690,439` vs `634,958`) because the `nav-skill` arm also added a regression assertion in `tests/Test-Efes.ps1`.

Next step: Run the multi-repo Token-Cost and Correctness Benchmark across unmapped and larger repositories.

## 2026-12-01 — General context management and handoff

Extended `skills/wrap-session/SKILL.md` and `docs/process/ai-session-protocol.md` into a general-purpose handoff and task-checkpoint capability without adding a new skill slot or per-turn model calls. Added local, gitignored, versioned task checkpoints (`docs/memory/checkpoints/<task-slug>.md`, `schema_version: 1`, target <= 2,500 bytes) with a `git check-ignore` safety guard, 4-step stale-revision and path verification on resume, verified-vs-reported separation, and delete-on-completion cleanup. Updated `.gitignore`, `scripts/Apply-Efes.ps1` (`.gitignore` seed + `wrap-session` upgrade hash), `tests/Test-Efes.ps1` (+ `tests/fixtures/wrap-session-before-checkpoints.md`), `docs/architecture/repo-map.md`, `skills/README.md`, and `docs/features/context-handoff.md`.

All 19 starter scenarios passed with `-WithGraphify` in both Windows PowerShell 5.1 (`powershell`) and PowerShell 7 (`pwsh`). A live 3-arm Codex (`gpt-5.6-sol`, `low` effort) resume check confirmed a 1,773-byte checkpoint cut fresh-resume tokens by 21.3% total / 30.5% uncached+output vs no checkpoint while preserving blockers and verified-vs-reported splits, and detected a stale revision (`ff4ed29` vs `2847534`) via git diff.

Next step: Coordinate with the upcoming efficient-codebase-navigation skill and broader multi-task token benchmark.

## 2026-12-01 — Compact AGENTS.md and repository map

Compacted root `AGENTS.md` from 118 lines (6,809 bytes) to 72 lines (5,071 bytes) while preserving sections `## 0.`–`## 11.`, `### NEVER`, security pointers, Design Chief and high-effort routing rules, and Graphify-first fallback guidance. Added a lightweight on-demand [repository map](../architecture/repo-map.md) (47 lines, 3,847 bytes) covering verified entry points, key symbols, module boundaries, routine-discovery exclusions, and map maintenance rules, and indexed it in `docs/README.md`. Recorded before/after file-byte baselines and a 3-lookup verification sample in [startup-context.md](../features/startup-context.md).

Verified zero broken links/paths, unchanged thin wrappers (`CLAUDE.md`, `GEMINI.md`, `README.txt`), and all starter scenarios passing with `-WithGraphify` in Windows PowerShell 5.1 and user-verified PowerShell 7 (`pwsh`).

Next step: Coordinate with the upcoming codebase-navigation skill and measure live LLM token usage in the benchmark.

## 2026-12-01 — Impeccable Design Chief

Efes installs the local `design-chief` skill and routes substantial interface design and independent UI reviews through Smart Routing. Every delegated assignment requires the newest eligible model generation for the assignment and at least high reasoning effort. The design workflow also runs inline. Upgrades replace recognized Efes routing skills and preserve customized skills.

All 18 starter scenarios passed with Graphify on PowerShell 7 and 5.1. Codex app-server and Antigravity ACP discovered both skills. Claude Code was signed out, so verification there covered installed files only. Reapplying Efes to this checkout upgraded both known Smart Routing copies without conflicts, then ran without changes. The local code map was refreshed.

Next step: Verify Claude Code skill discovery after sign-in when needed. The Graphify token benchmark remains open.

## 2026-11-30 — Ponytail audit

Efes now stops before writing when Git cannot verify the index and preserves removed files at reserved skill, parent, and graph paths. Setup activates the query rule after a compatible helper exists and checks that Claude imports a real shared rule file. Equivalent Markdown line endings and native imports are preserved.

Setup and querying share map metadata checks. Queries reject linked source paths and emit complete references within the output cap. The rules use targeted search for the rest of a session after a denied query.

All 17 starter checks passed with real Graphify on PowerShell 5.1 and 7. Reapplying Efes to this checkout produced no changes or conflicts, and the installed query returned a verified source reference.

Next step: Measure end-to-end savings in a client session that can run the query.

## 2026-11-30 — Graphify startup and shorter handoff

Efes offers standalone Graphify installation with consent, adds compatible startup rules, uses bounded project-local queries, and reuses source references for worker briefs. The Windows PowerShell 5.1 and PowerShell 7 starter suites pass with Graphify. Upgrade checks covered both published starters.

Codex policy blocked Graphify queries in the pilot. Attempts and fallback used 92.3% more tokens across three comparable tasks. Successful-query savings remain unverified and the rollout stays local. Antigravity discovered the rule, and its headless permissions blocked the command. Claude Code needs a fresh sign-in for live verification. [Benchmark](../features/graphify-first-benchmark.md)

The startup handoff now keeps current context and progress in the required read set. Completed entries are archived and decisions are loaded when relevant. [Startup context spec](../features/startup-context.md)

Next step: Reduce extra discovery tool calls before repeating the rollout benchmark.
