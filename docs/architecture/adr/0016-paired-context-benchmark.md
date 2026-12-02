# ADR-0016 — Measure context workflows with paired implementation tasks

- Status: Accepted
- Date: 2026-12-01

## Context

Earlier measurements varied in delivered test scope, cache warmth, and permission paths. A read-only answer check and a startup byte count cannot establish implementation quality or token savings.

## Decision

Use a frozen, counterbalanced schedule of independently graded implementation tasks. Prepare isolated copies of the same starting source for both arms, keep the task and model policy fixed, and account for cached usage, unavailable metrics, and local setup separately. Keep Codex CLI telemetry behind an adapter. Use the existing repository regression runners and fixture-specific behavior checks. Record all scheduled sessions, including pairs with missing evidence.

## Consequences

The benchmark can be rerun and reviewed offline from normalized results. A rollout recommendation depends on both correctness and complete matched token evidence. Successful mapping, denied mapping, and prepared checkpoint resume are different observed conditions. CI can run the offline checks without starting model sessions.

See [the benchmark protocol](../../features/token-cost-benchmark.md).
