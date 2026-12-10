# ADR-0021 — Verify worker effort and bounded PDF routes

## Status

Accepted. Restores the effort floor in [ADR-0015](./0015-high-worker-effort.md) and supersedes the worker tier and fallback defaults in [ADR-0020](./0020-opt-in-ants-collaboration.md).

## Decision

- Require a verified model and explicitly set high reasoning or higher for every worker. Use an unpinned role. Keep work inline when the client cannot guarantee the settings.
- Use local PDF extraction, rendering, or OCR first. For bounded PDF work, verify a lighter model's effective model, effort, and input support on a non-sensitive sample before sharing real documents. Keep other PDFs, uncertain output, and failed checks inline.
- Keep the owner's main session model fixed. Use a current general-purpose worker for substantial independent non-PDF work and require explicit authorization for specialist assignments.

## Consequences

[Smart Routing](../../../skills/smart-routing/SKILL.md) carries the policy into new EFES installs. Existing projects retain ownership of their customized rules and skill files. Clients without a verifiable reasoning control continue inline on the owner's model.
