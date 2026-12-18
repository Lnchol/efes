# Apply Efes

Start in the target project. Read its current rules and inspect its files. If the goal is unclear, ask one question about the intended outcome.

## 1. Set up the project

Windows Codex is the first acceptance target for the [one-line pinned bootstrap](./docs/features/project-bootstrap.md). It stages the reviewed installer temporarily and passes the project goal as data. Check the [prerequisites and trial outcome](./HOW-TO-USE.md#set-up-a-project) before using it.

### Apply from a reviewed checkout

Run the helper from a reviewed [Efes checkout](https://github.com/Lnchol/efes). Pass the folder the user opened and their goal as data. For each custom `AGENTS.md` or `CLAUDE.md` that can accept the Graphify rule or import without conflict, pass the file name in `-AdoptRules`. If an equivalent rule already works, keep it. When a custom policy conflicts or its intent is unclear, leave it in place and report the conflict.

```powershell
& '<Efes folder>/scripts/Apply-Efes.ps1' -Path '<target project folder>' -Goal '<project goal>'
# Optional: -ProjectIntent commercial_product|external_user_product|personal_internal|unknown
# Legacy update preview: -Channel stable -DryRun
# Approved update check: -Ref <reviewed-tag> -ExpectedCommit <full-sha> -Mode Check
# If both existing instructions are compatible, append -AdoptRules AGENTS.md,CLAUDE.md.
```

The helper returns `Added`, `Updated`, `Preserved`, `Conflicts`, `Source`, `UpdatePlan`, `Transaction`, `Graphify`, and `Map`, and records installed EFES metadata in `docs/efes/manifest.json`. Legacy Apply activates the Graphify startup rule when at least one compatible native query bundle is available. If Git state cannot be read, fix that before applying Efes. Inspect the actual changes and respect existing handoff and customized skills. See [self-update.md](./docs/features/self-update.md) for dry-run plans, exclusions, and rollback.

After applying EFES to a fresh or existing project, follow [Project skill selection](./skills/smart-routing/SKILL.md#project-skill-selection) from the installed Smart Routing skill to build the optional shortlist in the project handoff. Keep existing project instructions and context.

## 2. Select Graphify explicitly

The Windows Codex v1 bootstrap leaves Graphify off by default. Use the [profile policy](./docs/features/project-bootstrap.md#profile-and-installed-wiring) to select the local wrapper and probe an existing CLI. Build the map separately when needed.

For legacy Apply, if `Graphify.Status` is `missing`, offer to install the standalone `graphifyy` CLI using an available `uv` or `pipx`. `uv` can download a compatible Python runtime. Explain what will be installed. If the user accepts, repeat the same command with `-InstallGraphify`. Keep setup complete and the map pending if they decline, a package manager is unavailable, or verification fails. Follow the next action in the setup result.

`Map.Status` is separate from CLI availability. A project without indexable code can have a verified CLI and a pending map. Keep `graphify-out/` local and refresh it after relevant source changes. [Graphify installation](https://docs.graphify.com/open-source/installation)

## 3. Start coding with the map

- Open a fresh client session if the current one cached project rules or skills. Start each coding task with the bounded `efes-code-map` query when the map covers the checkout. Use targeted search when Graphify is unavailable or unhelpful.
- Use Smart Routing at the start of every project command. Try a tiny, read-only Intake using the cheapest verified fast route, with Terra preferred when eligible. Apply the document effort and format checks, honor any required deferral, and pass source-confirmed file and symbol references. Follow the stage and Git authorization rules for Assembly, QA, and Desk Ops. Use `wrap-session` at handoff. [Smart Routing](./skills/smart-routing/SKILL.md) · [Office route table](./skills/smart-routing/office-routes.json)
- Use `smart-routing` for material UI changes, standalone design review, programmatic video, and browser QA. It selects the Chief and relevant advisors with an inline default.
- For local Superpowers references, load the project skill by name or read its local `SKILL.md`. Use the workflows your client supports.

The [project interview](./docs/process/project-interview.md) is a reference for choices that arise. See the [Graphify-first spec](./docs/features/graphify-first.md) for the rollout checks.
