# Skills

A **skill** is a portable, tool-agnostic capability: a folder containing a
`SKILL.md` file with YAML frontmatter (`name`, `description`) and a Markdown
body, optionally bundling scripts or reference files alongside it. The agent
only loads a skill's `description` until it decides the skill is relevant, then
reads the full body — *progressive disclosure*.

`SKILL.md` is supported across Claude Code, Codex CLI, Cursor, Gemini CLI,
Copilot (agent mode), Cline, Roo Code, Goose, and more — so a skill written here
is **not locked to one agent**.

## Layout

```
skills/
  _template/SKILL.md     # copy this to start a new skill
  <skill-name>/SKILL.md  # one folder per skill (+ optional scripts/, refs/)
```

## Global meta-installer skill

- **[efes-install](./efes-install/SKILL.md)** — global/portable installer skill that lets you say `"implement efes into my current project"` or `"implement efes and begin new project"` in any folder. Installed once per machine via [`scripts/Install-EfesGlobal.ps1`](../scripts/Install-EfesGlobal.ps1) into `~/.agents/skills/efes-install` and `~/.claude/skills/efes-install` (intentionally skipped in `~/.gemini/config/skills/` to avoid duplicate skill warnings). It is **not** copied into downstream projects by `Apply-Efes.ps1`.

## Built-in (general, project-agnostic)

These are available in the Efes checkout for projects that use its governance kit. The starter installs Smart Routing, Design Chief, Founder (explicit-only, gated by project intent), Frontend Design, Remotion, Web App Testing, Grilling, Wrap Session, Starter Check, Ponytail, Efficient Codebase Navigation, efesmap, and Superpowers.

- **`wrap-session`** — end-of-session handoff plus compact, local, versioned task checkpoints (`docs/memory/checkpoints/`) with stale-state verification on resume.
- **`write-adr`** — scaffold a numbered ADR from the template.
- **`review-own-diff`** — self-review a change against the Definition of Done
  before declaring it done.
- **`clean-code`** — general code-quality rules (small single-responsibility
  files, naming, error handling, "why" comments, no god classes).
- **`write-tests`** — drive a change with tests: turn acceptance criteria into a
  failing test first, pin behavior/contracts, keep the suite green.
- **`ponytail`** — minimal-code discipline (vendored from
  [upstream](https://github.com/DietrichGebert/ponytail), `v5.3.3`, [MIT](./licenses/ponytail.txt)): the smallest complete change ladder — YAGNI → reuse → stdlib → installed dep → one line → minimum code. Governs *how much* code exists; `clean-code` governs its shape.
- **`caveman`** — terse chat output (vendored from
  [upstream](https://github.com/JuliusBrussee/caveman), `v5.1.0`, MIT): answer first, fluff gone, every technical fact kept verbatim. Conversation only — never repo files.
- **`spec-feature`** — scaffold a feature spec from the template before
  writing code.
- **`provider-audit`** — check external vendors sit behind an adapter, not
  called directly from domain code.
- **`module-boundary-check`** — check domains don't import each other
  directly and shared contracts live in one place.
- **`commit-msg`** — format/validate a commit message against the chosen
  convention, only once a commit has been explicitly asked for.

## Wiring and edits

Edit the source under `skills/`, then apply the starter in a fresh project to test the change. The helper copies complete bundles into `.agents/skills/` for Codex and Antigravity and `.claude/skills/` for Claude Code. It upgrades recognized Efes code-map, routing, and handoff bundles and preserves customized versions. Review other conflicts before updating a project.

The agent handling the user's main command is the Head Ant. It owns the response, decides whether delegation helps, and chooses how to coordinate the work. Respect the user's model settings and host permissions. No mandatory worker, role sequence or dispatch command.
- **[design-chief](./design-chief/SKILL.md)** — use pinned Impeccable guidance for direction and a single final design review.
- **[founder](./founder/SKILL.md)** — product positioning, marketing hypotheses, and synthetic user walkthroughs for eligible commercial or external-user products (explicit-only, gated by `docs/memory/project.json`).
- **[frontend-design](./frontend-design/SKILL.md)** — implement a validated UI brief with pinned Anthropic guidance.
- **[remotion-best-practices](./remotion-best-practices/SKILL.md)** — use scoped Remotion guidance for video compositions, motion, and captions.
- **[webapp-testing](./webapp-testing/SKILL.md)** — reproduce and verify web behavior with browser evidence.
- **starter-check** — check setup and report the first blocker.
- **grilling** — ask one consequential question and recommend an answer.
- **`efes-code-map`** — build, refresh, and query the local efesmap code map.
- **`efficient-codebase-navigation`** — navigate repositories with minimal tokens using repo maps, targeted symbol search, bounded line reads, exclusions, and stale-index fallback.
- **Superpowers** — complete skill bundles from v7.0.2, commit `22f0b463e7a5e579904dd6211a520321035526f7`. Keep upstream source unchanged. Put Efes-specific behavior in project rules and Efes-owned skills. See the [upstream repository](https://github.com/obra/superpowers/tree/v7.0.2/skills) and the [MIT license](./superpowers/LICENSE).

Project-local skills can be opened by plain name or read from their local path. A new session may be needed after applying Efes.

## Project-specific (added after the interview)

Once the stack and project type are known, the agent should **research and add
skills that fit this project** — from public skill registries or the web — as
new folders here (e.g. a framework's conventions, a testing approach, an API
client pattern). Keep each skill small, single-purpose, and in the repo language.

> Adding a non-trivial skill is a decision: note it in `docs/memory/decisions.md`
> (and an ADR if it changes how the project is built).
