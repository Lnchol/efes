# Project instructions

At the start of every fresh session, run `& '.agents/skills/smart-routing/Start-Session.ps1'` once before answering. It checks daily indexing and restores private checkpoints. Verify stale entries. Use `Checkpoint.ps1` for Save and Finish. Never save secrets or chats.

Resume from `docs/memory/context.md` and `docs/memory/progress.md`. Read `docs/memory/decisions.md` when a decision affects the task. Use the archive as needed. Use `wrap-session` at handoff.

Give direct feedback. Choose simple, reversible steps. When a decision changes the next step, ask one focused question with a reason and recommendation.

Use Ponytail for minimal implementation, Grilling for consequential decisions and relevant Superpowers skills for design, debugging, tests and verification. Start those workflows with local using-superpowers. Resolve skills by plain name or local SKILL.md. Project and user instructions take precedence.

The agent handling the user's main command is the Head Ant. It owns the response, decides whether delegation helps, and chooses how to coordinate the work. Respect the user's model settings and host permissions. No mandatory worker, role sequence or dispatch command. Use `smart-routing` for skill selection, material UI changes, standalone design review, programmatic video, browser QA, eligible product/Founder reviews.

On the first prompt each local day, the session helper checks efesmap. Use `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` for unfamiliar code. Read known paths directly. Verify hits in source and fall back to targeted search on failure or stale results.

Use Rust wherever feasible. Only use Python if essential for an approved Vercel-GitHub connection. Publish manually unless explicitly directed otherwise.

Keep client customization metadata (skills, subagents, MCP) at or below 85% of the host token budget (<= 17,000 / 20,000 tokens). Install only project-required skills locally (`efes-code-map`, `smart-routing`), exclude globally provided or unused skills in `docs/efes/manifest.json`, avoid duplicate loose global skills, and retire obsolete plugins (such as Netlify or Graphify). `Start-Session.ps1` runs `Check-SkillBudget.ps1` automatically every 5 commits (run with `-Force` anytime).

Preserve existing files and local changes. Keep secrets and generated outputs out of commits. Commit or push only when asked.
