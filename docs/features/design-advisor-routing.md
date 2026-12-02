# Design Chief and advisor routing

Material interface, video, and browser validation work enters through Smart Routing. The baseline router continues to handle work outside those categories.

One table in the Smart Routing bundle owns the mapping from task facts to role order. The lead determines the facts from the requested deliverable. The Chief owns the brief and assesses whether the delivered experience meets the agreed quality bar. Frontend Design, Remotion, and Web App Testing supply implementation or validation advice in their own phases. A design role can be applied inline, and an eligible worker can take an isolated assignment through the existing provider-specific access controls. Product requirements and accessibility determine the acceptance criteria.

Local native skills reuse pinned upstream reference text. The installer copies their reviewed files, preserves customized copies, and upgrades recognized Efes routing and Chief versions. Existing code-map availability controls its own startup instruction. The install adds zero executable upstream dependencies, and use of project tooling remains subject to client permissions.

Acceptance requires correct routing and exclusions, skill discovery and installer regressions, and verified design and browser quality when the target is runnable. See the upstream provenance and update notes added with the installed bundles.

## Routing

| Task | Selected roles |
| --- | --- |
| Material web UI creation or redesign | Design Chief, Frontend Design, then Web App Testing when the UI is runnable |
| Standalone critique or material design decision | Design Chief |
| Programmatic video, motion graphics, captions | Remotion. Include the Chief when brand direction is open |
| Browser QA or UI bug reproduction | Web App Testing. Include the Chief when the issue needs a material design decision |
| Small CSS or interaction animation | Direct implementation |
| Backend or maintenance | Ordinary Smart Routing |
| Mixed request | Apply the relevant clauses in order and deduplicate roles |

The [shared table](../../skills/smart-routing/design-routes.json) is applied to task facts by the lead and exercised directly by the starter tests. A small or ordinary route skips the advisor bodies. For a selected route, share a brief with enough detail to align the work and read the references needed to meet it. Prioritize clarity, accessibility, and professional finish. Correct material issues and recheck the affected states until the agreed quality bar is met or a concrete blocker remains. Use existing worker roles only for separately owned work or an independent review with a verified current model and high effort or higher.

## Sources and permissions

| Skill | Recorded upstream pin | Included material |
| --- | --- | --- |
| [Design Chief](../../skills/design-chief/SKILL.md) | [Impeccable be9e260](https://github.com/pbakaus/impeccable/tree/be9e2608003a9eb5248ce021c92789c014fd3360), Apache-2.0 | Reviewed shape and review sections, license |
| [Frontend Design](../../skills/frontend-design/SKILL.md) | [Anthropic e4bb5d9](https://github.com/anthropics/skills/tree/e4bb5d960d87126ff3b3a8af1a104b7db67560ba/skills/frontend-design), Apache-2.0 | Implementation guidance, license |
| [Remotion](../../skills/remotion-best-practices/SKILL.md) | [Codex plugin 7580c66](https://github.com/remotion-dev/codex-plugin/tree/7580c66d544f61b5b8b6710b40ff416564749d6a), v4.0.548, MIT | Composition, timing, captions, preview and render guidance, license |
| [Web App Testing](../../skills/webapp-testing/SKILL.md) | [Anthropic e4bb5d9](https://github.com/anthropics/skills/tree/e4bb5d960d87126ff3b3a8af1a104b7db67560ba/skills/webapp-testing), Apache-2.0 | Browser testing guidance, license |

Each bundled reference records the source path and revision. The installer copies Markdown, notices, and native invocation metadata without running upstream programs. The Remotion runtime has its own license and project dependencies. Browser checks use a supported project runner, native browser, or Playwright. If a browser, runtime, or verified bundle is missing, use the project's available checks and identify what could not be run.

## Install and update

Run the standard [starter installation](../../EFES.md) or reapply it to the target project. The installed layout is `.agents/skills/` for Codex and Antigravity and `.claude/skills/` for Claude Code. The three advisor entries use Codex explicit-only invocation. EFES selects the exact project-local path. An installed upstream copy may be reused when it matches the reviewed source and is supported by the client.

Reapplying upgrades exact recognized prior Smart Routing, Chief, and starter rule versions. Project-owned variations are preserved. For a future upstream advisor refresh, compare the pinned diff, review commands and the license, update the reference provenance, and test discovery and both native layouts. To refresh an existing exact older advisor bundle after review, save a copy outside the native skill folders and reapply the installer. Keep customized versions and inspect the reported conflicts.

## Evaluation

```powershell
pwsh -NoProfile -File ./tests/Test-Efes.ps1 -WithGraphify
powershell -NoProfile -File ./tests/Test-Efes.ps1 -WithGraphify
pwsh -NoProfile -File ./tests/Invoke-DesignRoutingComparison.ps1 -BaselineRoot '<checkout of 08c5cc7>' -Output '<new artifact directory>'
```

The [Fieldwork fixture](../../tests/fixtures/design-routing-eval/README.md) fixes the prompts, starting bytes, behavior checks, and rubric. The comparison defaults to `gpt-5.6-sol` at low effort with a ten-minute session cap and the same workspace-write settings per arm. Design runs baseline first and QA runs the new workflow first. The default evaluator requires Node.js 22+ and Edge. Model transcripts, usage counters, scope checks, and independent browser evidence remain in the output directory. Claims about skill reads distinguish observed trace commands from session self-report.

One pair per task is a pilot. Record failures and unavailable metrics. Use token and latency measurements as operational telemetry. Design readiness follows the quality checks and review evidence.


### 2026-12-02 pilot

The initial matched design and QA pairs completed four model sessions. Both arms passed their two independent host browser and file-scope checks. Across the two pairs, reported total tokens were 1,461,674 baseline and 1,440,101 candidate. Uncached input plus output was 89,386 and 104,677. Agent latency totaled 420.730 and 397.433 seconds. A new QA run loaded only its browser advisor, and the initial design run omitted Frontend Design. The CLI sandbox blocked browser startup in both arms. The host grader verified the fixes and reproduced the frozen keyboard defect.

A separate design rerun after strengthening the phase-selection instructions verified that the three relevant design roles loaded and passed both browser viewports using the host grader. It had no matched baseline rerun. These samples do not establish token savings. Live discovery was confirmed on Codex. Both installed layouts were tested on disk.
