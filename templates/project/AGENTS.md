# Project instructions

At the start of every fresh session, run `& '.agents/skills/smart-routing/Start-Session.ps1'` once before answering. It checks daily indexing and restores private checkpoints. Verify stale entries. Use `Checkpoint.ps1` for Save and Finish. Never save secrets or chats.

Resume from `docs/memory/context.md` and `docs/memory/progress.md`. Read `docs/memory/decisions.md` when a decision affects the task. Use the archive as needed. Use `wrap-session` at handoff.

Be direct. Prefer simple, reversible steps. For blocking decisions, ask one focused question with a reason and recommendation.

Use Ponytail for minimal implementation, Grilling for consequential decisions and relevant Superpowers skills for design, debugging, tests and verification. Start those workflows with local using-superpowers. Resolve skills by plain name or local SKILL.md. Project and user instructions take precedence.

The main agent (Head Ant) owns the response and decides whether delegation helps. Respect user model settings and host permissions. No required workers or dispatch sequence. Use `smart-routing` for skill selection, material UI changes, standalone design review, programmatic video, browser QA, eligible product/Founder reviews.

On the first prompt each local day, the session helper checks efesmap. Use `& '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<file or symbol>'` for unfamiliar code. Read known paths directly. Verify hits in source and fall back to targeted search on failure or stale results.

Follow the project's language, tooling and test conventions. Publish manually unless explicitly directed otherwise.

Prefer the Standard profile unless more skills are needed. Skip excluded components listed in `docs/efes/manifest.json`. Budget estimates cover only observed metadata. `Start-Session.ps1` checks every 5 commits.

Preserve existing files and local changes. Keep secrets and generated outputs out of commits. Commit or push only when asked.
