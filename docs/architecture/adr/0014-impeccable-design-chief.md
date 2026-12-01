# ADR-0014 — Route interface design through the Design Chief

## Status

Accepted. Builds on [ADR-0011](./0011-session-verified-routing.md).

## Decision

Package the Impeccable-inspired Design Chief as an Efes-owned Markdown skill. Smart Routing assigns it as a specialty through the active client's eligible worker controls. Use the same skill inline when the work is tightly coupled or the client cannot verify a current model at high effort or higher. The lead retains design decisions and integration.

The upstream installation would provide a broader workflow, including a detector, hooks, and live editing. The portable skill fits Efes's existing project-local installer and uses inspection tools already available in the active client. It adds no executable dependency, hooks, or client-specific model settings.

## Consequences

The same design workflow ships in both native skill layouts and runs without a network connection. Its evidence depends on the project's available render and interaction tools. Existing custom skills take precedence. See the [feature spec](../../features/design-chief.md).
