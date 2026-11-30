# ADR-0012 — Graphify first for coding tasks

## Status

Accepted

## Decision

Efes puts a short Graphify discovery rule in the canonical project instructions. Each coding task starts with a focused query against a usable local map. Agents check important findings in source, use targeted search when the map is unavailable or unhelpful, and reuse verified references in worker briefs.

Offer standalone Graphify installation during project setup when the CLI is absent. Keep the offer in the setup conversation and require explicit acceptance before invoking a package manager. Efes owns project rule setup and map generation.

## Consequences

The same rule applies across clients. Source retains authority over code behavior and Smart Routing retains authority over model and effort. Even a small task incurs an initial query. The rollout requires net measured savings against targeted search with equally correct results. See the [feature spec](../../features/graphify-first.md).
