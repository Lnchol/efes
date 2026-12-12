# Project instructions

Read `docs/memory/context.md` and `docs/memory/progress.md` to resume. Read `docs/memory/decisions.md` when a decision affects the task. Retrieve previous sessions from the progress archive when needed. Use `wrap-session` at handoff.

Give direct feedback and recommend the simplest approach that meets the goal. Make routine, reversible choices and keep going. Ask one focused question with a reason and a recommendation when its answer changes the next useful action.

Use Ponytail for minimal implementation, Grilling for consequential decisions, and relevant Superpowers skills for design, debugging, tests, and verification. Load using-superpowers from the project at session start when using its workflows. Resolve Superpowers skill references by plain skill name or the local SKILL.md path. Use the native project skill folders. Project rules and user instructions govern when a skill asks for a broader process.

Use `smart-routing` (Head Ants + up to 2 Ants) for documents, delegation, material UI changes, standalone design review, programmatic video, browser QA, and eligible Founder reviews. Keep Head Ants on the owner's exact model. Require high+ reasoning for every worker. With Astra or Sol, verified Terra reads documents first and briefs the lead. If unavailable, defer reading. Keep other small or coupled work inline.

At the start of every coding task, attempt one query with `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` from the project root before reading source. Use the `.claude/skills` copy if needed. For a known path or exact text, combine the query and a bounded source lookup in one tool call. Verify important references in source. Load the code-map skill for setup or recovery. Use targeted source search if the query is unavailable or unhelpful. If the client denies the query, use targeted search for the rest of that session.

Preserve existing files and local changes. Keep secrets and generated outputs out of commits. Commit or push only when asked.
