# Founder skill — commercial product and synthetic user validation

Reusable native EFES skill ([SKILL.md](../../skills/founder/SKILL.md)) for improving externally marketable products developed with EFES. It is disabled by default for EFES itself and other personal/internal or unknown-intent projects.

## Project eligibility (`docs/memory/project.json`)

Every starter checkout receives a small Git-tracked `docs/memory/project.json` (`schemaVersion: 1`):

```json
{
  "schemaVersion": 1,
  "intent": "unknown",
  "founder": {
    "enabled": null,
    "domain": null
  }
}
```

| `intent` | Default Founder state | Example |
| --- | --- | --- |
| `commercial_product` | Optional, eligible when task matches | CMM / MeasureMate (B2B engineering) |
| `external_user_product` | Optional, eligible when task matches | EKIptv (B2C consumer distribution) |
| `personal_internal` | Disabled automatically | EFES toolkit itself |
| `unknown` (or missing file) | Disabled automatically; ask only when material | Fresh starter default |

- **Bootstrap flags:** Pass `-ProjectIntent commercial_product` or `-ProjectIntent external_user_product` to `scripts/Apply-Efes.ps1`, and optionally `-DisableFounder` to force `founder.enabled: false`. Repeat runs preserve an existing `docs/memory/project.json`.
- **No inference:** Eligibility is never inferred from a UI, repository visibility, or technology stack.
- **Scoped opt-in and opt-out:** An explicit user request authorizes one scoped Founder analysis without modifying `docs/memory/project.json`. Setting `founder.enabled: false` or opting out in the prompt disables Founder even on eligible projects.

The [Windows Codex v1 bootstrap profile](project-bootstrap.md#profile-and-installed-wiring) narrows this policy to `commercial_product`. A project with `profile.wiring: codex-v1` also needs an enabled Founder entry in the installed receipt and no effective `skill:founder` exclusion. The installer preserves existing project intent and explicit opt-outs.

## Task routing and role boundaries

Smart Routing evaluates [founder-routes.json](../../skills/smart-routing/founder-routes.json) only on product strategy, feature prioritization, customer experience, onboarding, pricing hypotheses, positioning, launch readiness, market research, or product milestone/feedback reviews. Routine bug fixes, internal refactors, dependency updates, and unrelated technical work skip Founder completely.

- **Lazy modules:** Only matching files under `skills/founder/references/` load (`marketing.md`, `synthetic-users.md`, `b2b-engineering.md`, `b2c-consumer.md`).
- **Codex explicit-only policy:** `skills/founder/agents/openai.yaml` sets `allow_implicit_invocation: false`.
- **Boundaries on mixed tasks (zero duplicate design review):**
  - **Founder:** Product value, positioning, pricing hypotheses, and synthetic user-journey friction. No automatic code edits or task creation.
  - **Design Chief (`design-chief`):** Visual/UX design direction and the single design review.
  - **Web App Testing (`webapp-testing`):** Browser/runtime execution and observed evidence. When runtime is unavailable, Founder marks runtime verification as unverified and outputs `[Simulated]` hypotheses only.
  - **Engineering agents:** Implementation, technical correctness, and metrology/engineering validation gates.

## Validation boundaries

Synthetic personas are exploratory hypotheses — never real customers, validated product-market fit, conversion data, or willingness-to-pay evidence. Never count them as customer interviews, paid pilots, or verified commercial readiness. Never contact customers, post marketing, spend money, publish products, or transmit confidential data without explicit user approval.

## Representative feedback report examples

### Example 1 — B2B engineering (CMM / MeasureMate, runtime unavailable)

*Runtime note: No live Windows build or browser session was available during this review; all runtime behaviors are unverified and persona reactions below are `[Simulated]` hypotheses grounded in inspected CLI/report artifacts.*

#### Must-fix

| User segment | Journey | Finding | Evidence type | Impact | Confidence | Suggested change | Effort | Acceptance test | Linked Big Goal |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Quality engineer & IT/procurement (grouped) | First offline inspection report export | Exported PDF/CSV report header omits software build hash and datum reference frame ID, blocking audit traceability in air-gapped QA labs. | `[Observed]` in report template; adoption block `[Simulated]` | High | Medium | Include deterministic build version, datum frame ID, and offline timestamp in report metadata without altering tolerance math. | S | Export sample inspection run offline and assert header contains build hash, datum ID, and unchanged metrology pass/fail values. | Shop-floor audit readiness |

#### Optional suggestions

| User segment | Journey | Finding | Evidence type | Impact | Confidence | Suggested change | Effort | Acceptance test | Linked Big Goal |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CMM programmer | First fixture setup | Default tolerance units are only shown in settings rather than inline next to input fields, likely slowing repeat setup. | `[Simulated]` (static UI copy inspection) | Medium | Low | Display active unit (`mm`/`in`) inline beside numeric tolerance inputs. | S | Inspect rendered setup dialog or unit test verifying unit label renders next to tolerance input. | Faster program setup |

*Real-user validation needed: Confirm audit header requirements and pricing/deployment packaging with 3–5 real shop-floor quality engineers and IT buyers before freezing launch scope.*

### Example 2 — B2C consumer (EKIptv, mixed UI + observed browser trace)

*Scope note: Visual hierarchy and styling polish belong to `design-chief`'s single review; this Founder pass covers onboarding value and viewer-journey friction only.*

#### Must-fix

| User segment | Journey | Finding | Evidence type | Impact | Confidence | Suggested change | Effort | Acceptance test | Linked Big Goal |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| First-time nontechnical user & TV remote user (grouped) | Initial authorized playlist setup | Empty-state screen asks for a raw "M3U URL" with no plain-language explanation or remote-friendly focus ring on the primary input, causing setup abandonment. | `[Observed]` empty-state label and missing D-pad focus in `webapp-testing` trace; abandonment risk `[Simulated]` | High | Medium | Add plain-language setup helper explaining authorized provider playlist entry and ensure visible initial focus on the input control. | S | Launch fresh app with D-pad/keyboard only, confirm visible focus on first control, and complete authorized test playlist entry. | Frictionless first-run onboarding |

#### Optional suggestions

| User segment | Journey | Finding | Evidence type | Impact | Confidence | Suggested change | Effort | Acceptance test | Linked Big Goal |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Frequent viewer | Returning to favorite channels | Favorites are buried two levels below all-channel browse. | `[Simulated]` (navigation map walkthrough) | Medium | Low | Pin a "Favorites" row at the top of the home shelf once the user saves at least one channel. | M | Save one authorized channel, reload home screen, and verify Favorites row appears first with zero unauthorized telemetry. | Daily retention and usability |

*Real-user validation needed: Run moderated first-run setup sessions with 5+ nontechnical living-room viewers using actual TV remotes before claiming onboarding readiness.*

## Measured context overhead

Measured file byte counts (exact) and rough token estimates (~4 characters/token, labeled as estimates — not live model billing):

| Context slice | Measured bytes | Estimated tokens (~4 chars/tok) | When loaded |
| --- | ---: | ---: | --- |
| `templates/project/AGENTS.md` delta (`2,064 B` vs `2,030 B`) | +34 B | ~9 | Always-on starter rules |
| Idle / ineligible / routine task Founder body | **0 B** | **0** | Never loaded when excluded |
| `skills/smart-routing/SKILL.md` delta (`8,110 B` vs `6,574 B`) | +1,536 B | ~384 | Only when Smart Routing opens |
| `skills/smart-routing/founder-routes.json` | 2,263 B | ~566 | Only on Founder route checks |
| `docs/memory/project.json` | 119 B | ~30 | Only on Founder eligibility check |
| `skills/founder/SKILL.md` | 4,050 B | ~1,013 | Only when Founder activates |
| `references/marketing.md` | 1,402 B | ~351 | Lazy: positioning/strategy tasks |
| `references/synthetic-users.md` | 1,614 B | ~404 | Lazy: walkthrough/milestone tasks |
| `references/b2b-engineering.md` | 1,045 B | ~261 | Lazy: B2B engineering only |
| `references/b2c-consumer.md` | 977 B | ~244 | Lazy: B2C consumer only |
| **Total B2B marketing-only load** (routes + profile + core + marketing + B2B) | **8,879 B** | **~2,220** | Eligible B2B marketing task |
| **Total B2C walkthrough load** (routes + profile + core + synthetic + B2C) | **9,023 B** | **~2,256** | Eligible B2C walkthrough task |
