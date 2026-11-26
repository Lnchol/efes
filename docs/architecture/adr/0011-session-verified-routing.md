# ADR-0011: Verify worker eligibility at dispatch

## Status

Accepted. Replaces the model-generation defaults in ADR-0009. Its task assessment and role boundaries still apply.

## Decision

Ship a shared `smart-routing` project skill that requires evidence from the active client's worker controls and current inventory. Both new project guidance and Efes's own rules invoke it before delegation. Roles describe ownership and access. The lead chooses a verified model and effort for each actual assignment.

## Consequences

The same policy works across clients and model changes without a release to update stored IDs. If a client cannot prove an eligible model and effort, the lead continues inline. This is a dispatch procedure. The host still owns which controls and telemetry are available.
