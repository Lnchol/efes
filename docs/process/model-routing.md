# Assessing work before model selection

`AGENTS.md` section 10 is the policy source. This companion explains how to
apply it; the role templates supply responsibility and access only.

## Request assessment

Start with the user's intended outcome and scope. Distinguish implementation,
research, review and planning; preserve explicit restrictions and settings.
Do enough discovery to answer the questions below. Unknown facts remain unknown.

- Complexity: is this mechanical, bounded by an established contract, complex
  across contracts, or deep work whose design or cause is unresolved?
- Uncertainty: are relevant facts and expected behavior known, partly known,
  or unresolved? A long prompt with a precise recipe can still be bounded.
- Consequence: what can a mistake actually damage? Review gates, machine
  behavior, security, irreversible migrations and data loss impose a high
  effort floor. Merely mentioning a risky domain does not.
- Decomposition: can substantial responsibilities run independently, with
  separate file ownership and concrete acceptance checks? Shared edits or
  unresolved dependencies require sequencing.

Use the defaults in `AGENTS.md`, then check actual model availability, supported
efforts and required context. Prefer a small relevant handoff over guessing a
context-window requirement. Missing required metadata blocks worker dispatch.
Preserve the user's explicit worker settings exactly; never fabricate an
override from inherited main-chat settings. Automatic selection stops at xhigh.

For a reusable handoff, record: outcome; scoped task; assessed kind;
uncertainty; consequence; real risks; independence and ownership; selected
model/effort; override or fallback reason; acceptance check. A short commentary
can communicate the material choice. Do not expose private chain of thought.

## Examples

These are policy examples, not a measured accuracy or cost benchmark.

| Request and actual scope | Assessment | Codex recommendation | Delegation |
| --- | --- | --- | --- |
| Rename a heading in an architecture document | mechanical, low uncertainty/consequence | Sol/low | main chat |
| Wire an existing handler to a button | bounded established contract | Sol/medium | usually main chat |
| Compare primary-source documentation about drawing formats | ordinary research, no geometry interpretation | Sol/medium | one worker if substantial |
| Review a small documented helper | ordinary review | Sol/medium | main chat or one isolated review |
| Change a human-approval gate | consequential behavior | Sol/high | scoped implementation and independent review when warranted |
| Resolve unexplained concurrent data corruption | deep diagnosis; high uncertainty and high consequence | Astra/xhigh | one focused specialist; sequence dependent fixes |
| Implement two independent established modules | bounded work with separate ownership | route each worker separately | two parallel workers |
| User explicitly requests Sol/low for a deep task | explicit supported override | Sol/low; state material limitations | preserve scope and validation requirements |
| Astra is unavailable for deep work | explicit availability evidence | eligible Sol with an explained fallback | only if its support/context qualify |
| Model effort support is unknown | incomplete metadata | no worker recommendation | continue in main chat |

Reassess on new evidence rather than starting every task on the strongest
settings. Stop and reroute the remaining scope when a bounded task turns into
unknown-cause debugging; preserve its evidence and edits in the handoff.

## Tool capabilities and limits

Codex role TOMLs are registered in `.codex/config.toml` without model or effort
pins. Use dispatch controls only when the running tool exposes and supports
them. A fixed native role may require a generic worker with the same instructions.
The main session is never silently switched or relaunched to apply routing.

Claude role frontmatter omits `model`; the tool's model precedence applies.
Where a verified per-call override exists, use it. Where it does not, inheritance
is not adaptive model selection: keep work in the main chat or explicitly
confirm a persistent role setting with the user. Do not write Codex model IDs
or invented effort fields into Claude configuration. See the
[official subagent configuration](https://code.claude.com/docs/en/sub-agents).

No Python environment, weights, MCP server, API credentials, hosted inference,
plugin or download is required by this bootstrap policy. A project may integrate
a router later, but that is a separate authorized choice. If integrated, verify
the current schema/source version before relying on a cached decision, and
record the selected pair before dispatch. A policy document alone cannot enforce
that the orchestrator follows it, prove backend model telemetry, or establish
routing quality or savings.
