# Efficient codebase navigation

## Outcome

Provide a reusable, tool-agnostic Efes skill (`efficient-codebase-navigation`) that helps coding agents locate, understand, and modify code accurately without scanning whole repositories, dumping full files, or looping on stale or blocked indexes.

## Workflow

1. **Orient from lightweight maps:** Read root `AGENTS.md`, any linked repository map (`docs/architecture/repo-map.md`, `REPO-MAP.md`), and only the active task checkpoint in `docs/memory/checkpoints/` if resuming. Honor nested directory-scoped `AGENTS.md` files and never treat starter templates (`templates/project/AGENTS.md`) as active repo rules.
2. **Probe an available index once, then fall back immediately:** When a project configures a local index (such as `efes-code-map` / `Query-CodeMap.ps1` or LSP/MCP) that covers the target file type, run at most one focused query (combined with a bounded source lookup when a path or symbol is already known). On miss, stale map, unsupported file type, unavailability, or client denial, fall back to targeted source search for the rest of the session.
3. **Search by exact symbol or path with exclusions:** Use `rg`, `git grep`, `Select-String`, or native search tools scoped to the owning directory. Exclude generated, vendor, build, fixture, and mirror paths (`node_modules/`, `vendor/`, `.venv/`, `__pycache__/`, `dist/`, `build/`, `out/`, `target/`, `graphify-out/`, `.agents/skills/`, `.claude/skills/`, `skills/superpowers/`, `tests/fixtures/`, `docs/memory/checkpoints/`, plus `.gitignore` / `.graphifyignore`).
4. **Read bounded line ranges:** Open only the matched symbol and ~30–80 lines of surrounding context instead of whole files. Expand only to direct callers, interfaces, or contracts needed for a safe edit.
5. **Edit narrowly, test narrow-then-full, and reuse references:** Verify callers in source before changing code, run the narrowest relevant check before the full regression suite, and pass confirmed `path:line` + `symbol` references to subagents (`smart-routing`) or checkpoints (`wrap-session`).

## Installation and usage

- **In an Efes project:** Run `& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<target project>' -Goal '<goal>'`. The installer copies `skills/efficient-codebase-navigation/SKILL.md` into `.agents/skills/efficient-codebase-navigation/` and `.claude/skills/efficient-codebase-navigation/` while preserving any customized copy.
- **Standalone in any repository:** Copy `skills/efficient-codebase-navigation/` into `.agents/skills/` (Codex, Antigravity) and/or `.claude/skills/` (Claude Code). No external packages, wrapper scripts, or Graphify installation are required.

## Worked example

**Task:** Locate where Efes checks Git index readability before writing starter files and verify the thrown error message.

1. Read `AGENTS.md` §5 and `docs/architecture/repo-map.md` -> identifies `scripts/Apply-Efes.ps1` as the installer and excludes `.agents/skills/`, `.claude/skills/`, `skills/superpowers/`, `tests/fixtures/`, and `graphify-out/`.
2. Run one targeted search (`git grep -n "ls-files --deleted" -- scripts/`) -> hits `scripts/Apply-Efes.ps1:37`.
3. Read only lines 24–51 of `scripts/Apply-Efes.ps1` -> verifies `'Git index state could not be read. Fix the index before applying Efes.'` at line 38 without reading the rest of the 399-line script or any unrelated directory.
4. Run the focused check or `./tests/Test-Efes.ps1` after any edit and cite `scripts/Apply-Efes.ps1:34-43` in handoff notes.

## Acceptance criteria

- Fresh setup installs identical `efficient-codebase-navigation/SKILL.md` copies in `.agents/skills/` and `.claude/skills/`; repeat apply is a no-op; upgrades add the missing skill while preserving customized copies.
- A representative agent locates and modifies relevant code and verifies it with a targeted test without reading the whole repo or excluded vendor/build/mirror trees.
- When a local index is stale, the agent probes at most once, falls back cleanly to targeted search, and preserves correctness.
- Token usage, command counts, and correctness are measured directly in paired runs rather than assumed.

## Comparison results

### Automated starter suite (2026-12-01)

- `powershell -NoProfile -File ./tests/Test-Efes.ps1 -WithGraphify` (Windows PowerShell 5.1): exit `0`, **19/19 PASS**.
- `pwsh -NoProfile -File ./tests/Test-Efes.ps1 -WithGraphify` (PowerShell 7): exit `0`, **19/19 PASS**.
- Verified fresh install ships matching `efficient-codebase-navigation/SKILL.md` copies in `.agents/skills/` and `.claude/skills/`, repeat apply is a no-op, and upgrades add the skill to compatible layouts while preserving customized copies as conflicts.

### Live paired A/B pilot (2026-12-01)

Measured in isolated temporary Git checkouts with `codex-cli 0.146.0`, `gpt-5.6-sol` at `low` reasoning effort, `--ephemeral --json`, single run per arm. Both arms included identical ignored `vendor/` and `dist/` decoy files with lookalike symbols and Efes's compact `AGENTS.md` + `docs/architecture/repo-map.md`.

| Task & arm | Sandbox | Commands | Map probes | Decoy reads | Elapsed | Total tokens | Uncached + output | Outcome |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `T1-LocateEdit` (`baseline`) | `workspace-write` | 11 | 1 | 0 | 152.0 s | 634,958 | 51,406 | Edited `GraphifyCli.ps1` + verified in PowerShell |
| `T1-LocateEdit` (`nav-skill`) | `workspace-write` | 13 | 1 | 0 | 206.0 s | 690,439 (+8.7%) | 53,127 (+3.3%) | Edited `GraphifyCli.ps1` + added regression assertion in `Test-Efes.ps1` + verified in PowerShell |
| `T2-StaleFallback` (`nav-skill`) | `read-only` | 3 | 1 | 0 | 45.1 s | 146,080 (-22.8%) | 36,128 (+95.3%, cold first) | 1 stale-map probe, immediate fallback, exact line/error cited |
| `T2-StaleFallback` (`baseline`) | `read-only` | 4 | 0 | 0 | 54.1 s | 189,252 | 18,500 (warm second) | Exact line/error cited |

- **Observed takeaway:** On the stale-index fallback task (`T2`), `efficient-codebase-navigation` reduced total tokens by **22.8%** (`146,080` vs `189,252`), commands from 4 to 3, and elapsed time from 54.1 s to 45.1 s with zero decoy reads and at most one index probe. On the edit task (`T1`), the `nav-skill` arm used +8.7% more total tokens because it also added a regression assertion in `tests/Test-Efes.ps1` (whereas baseline edited only `GraphifyCli.ps1`).
- **Limitations:** Single-run pilot on one client (`codex`) and a small repo that already ships compact `AGENTS.md` + `docs/architecture/repo-map.md`; prompt-cache warmth affected uncached input between arm 1 and arm 2 on `T2`. Broader multi-repo, multi-run, and cross-client measurements belong in the Token-Cost and Correctness Benchmark.
