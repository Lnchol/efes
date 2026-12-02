# ADR-0020 — Secure opt-in Graphify + Gemini semantic extraction

## Status

Accepted

## Decision

Extend `skills/efes-code-map/` with user-scoped Windows DPAPI credential storage (`Manage-GeminiSecret.ps1`, `%LOCALAPPDATA%\efes\secrets\gemini-api-key.dpapi`), per-project cloud-data consent in `docs/memory/project.json` (`semanticConsent`, `freeTierAcknowledged`, `model: null` delegating to Graphify's built-in free-tier Gemini Flash default), expanded secret/IPTV/DB/userdata exclusions plus pre-transmission content screening (`Test-EfesSemanticSafety`), child-process-only `GEMINI_API_KEY` injection with other-provider key stripping and output redaction, and bounded AST-first semantic updates (`Update-CodeMap.ps1 -Semantic`) that always fall back cleanly to local deterministic AST.

## Consequences

- Downstream EFES projects can share one user-scoped encrypted Gemini credential without ever storing secrets in repositories, manifests, `AGENTS.md`, logs, argv, or plaintext env vars.
- Local AST remains the default everywhere; denied consent, missing/revoked keys, quota exhaustion (`429`), or secret-screen hits degrade safely to local AST with zero silent paid or alternative cloud fallback.
- Live token-saving claims remain gated on Stage 2 paired pilot evidence after user key provisioning. See [graphify-gemini-integration.md](../../features/graphify-gemini-integration.md).
