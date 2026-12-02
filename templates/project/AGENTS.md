# Project instructions

Read `docs/memory/context.md` and `docs/memory/progress.md` to resume. Read `docs/memory/decisions.md` when a decision affects the task. Retrieve previous sessions from the progress archive when needed. Use `wrap-session` at handoff.

Give direct feedback and recommend the simplest approach that meets the goal. Make routine, reversible choices and keep going. Ask one focused question with a reason and a recommendation when its answer changes the next useful action.

Use Ponytail for minimal implementation, Grilling for consequential decisions, and relevant Superpowers skills for design, debugging, tests, and verification. Load using-superpowers from the project at session start when using its workflows. Resolve Superpowers skill references by plain skill name or the local SKILL.md path. Use the native project skill folders. Project rules and user instructions govern when a skill asks for a broader process.

Use the project-local `smart-routing` skill for material UI changes, standalone design review, programmatic video, browser QA, eligible product/Founder reviews, and before delegating. Verify that this client can use the newest eligible model generation for the assignment with at least high reasoning effort. Keep small or tightly coupled work inline, and stay inline when the required worker settings cannot be verified.

At the start of every coding task, attempt one query with `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` from the project root before reading source. Use the `.claude/skills` copy if needed. For a known path or exact text, combine the query and a bounded source lookup in one tool call. Verify important references in source. Load the code-map skill for setup or recovery. Use targeted source search if the query is unavailable or unhelpful. If the client denies the query, use targeted search for the rest of that session.

Preserve existing files and local changes. Keep secrets and generated outputs out of commits. Commit or push only when asked.
