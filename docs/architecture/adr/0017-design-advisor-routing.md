# ADR-0017 — Route design work through scoped upstream advisors

## Status

Accepted. Extends [ADR-0014](./0014-impeccable-design-chief.md).

## Decision

Use the existing Smart Routing skill to select the Design Chief, Frontend Design, Remotion, and Web App Testing through one table of task facts. Treat the roles as logical stages. Inline is the default, with existing access and model controls for eligible delegated work. Reuse an accepted brief and judge readiness by clarity, accessibility, and professional finish. Recheck material issues after correction. Use token metrics as operational telemetry.

Ship pinned upstream guidance as reviewed local references under the native skill bundles. Project tooling retains its own runtime permissions and installation lifecycle. Continue the existing routing flow for backend, maintenance, and small styling work.

## Consequences

New projects receive the inline routing trigger. Known starter copies receive a scoped upgrade, and project-owned files are preserved. The local bundle has no automatic upstream execution. Source revisions, validation, and upgrade instructions live in the [feature spec](../../features/design-advisor-routing.md).
