# ADR-0015 — Require at least high reasoning effort for delegated work

## Status

Accepted. Supersedes the adaptive low and medium effort defaults in [ADR-0009](./0009-adaptive-worker-routing.md). Extends the client eligibility checks in [ADR-0011](./0011-session-verified-routing.md).

## Decision

Before each dispatch, replacement, or resume, verify the newest eligible model generation in the tier suited to the assignment and explicitly set high reasoning effort or higher. Use the general-purpose tier for bounded work and the most capable eligible tier for deep, uncertain, or consequential work. Leave main-chat settings to the user.

## Consequences

Small and tightly coupled work stays inline. The lead also works inline when the client cannot verify and apply the required worker settings. Role templates continue to describe responsibilities and access. The active client owns the model inventory and dispatch controls.
