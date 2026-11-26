# Progress

> Newest entry on top. Each entry: what changed + the **Next step**.

## 2026-11-26 — Current subagent routing and starter fixes

Made Smart Routing the default for new projects and the Efes lead. It checks the actual role and context mode, current model availability, supported effort, and required access before delegation. Updated Grilling, Wrap Session, and Code Map. Added a short Starter Check that reuses the existing suite.

A current Codex worker accepted an explicit `gpt-6.2-sol` / `high` request for a read-only bug audit. Fixed the non-Git probe on Windows PowerShell 5.1, staged-rename protection, and malformed Graphify node status. Nine regression scenarios passed on PowerShell 5.1 and 7 with installed Graphify. Codex listed the five changed skills in repo scope. Reapplying Efes to this checkout preserved the existing map and reported no conflicts.

Next step: verify another client's live worker controls when available. See [ADR-0011](../architecture/adr/0011-session-verified-routing.md).

## 2026-11-26 — Prompt-driven project starter

Implemented project-local setup for new and existing folders. EFES.md starts
from a prompt and defers questions until they affect the next action. The
PowerShell helper adds a shared handoff and native copies of Grilling,
Ponytail, Superpowers v7.0.2, and Efes's Graphify skill. Setup preserves
existing rules, notes, and skill bundles. The map builds locally when possible.

Verification on Windows: six setup scenarios passed, including repeat
application, conflicts, linked paths, tracked deletions, pending-map recovery, and
Graphify refresh/query. Codex listed the project skills and read the handoff.
Antigravity CLI expanded the project Graphify and Superpowers skills. Claude Code's local files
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
