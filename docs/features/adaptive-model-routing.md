# Feature: adaptive worker model and effort selection

## Status

Historical implementation. [Current subagent routing](./current-subagent-routing.md) replaces the model-generation and effort defaults.

Implemented under the user's 2026-10-04 request; the user explicitly authorized
committing and pushing Efes on the same date. Structural validation passed;
live bootstrap/worker dispatch was not run because the subagent account limit
was reached.

## Problem

Role-specific model and effort pins and the strongest-manager recommendation
prevent the lead from choosing settings for the actual scoped work. Small edits
can trigger an unnecessary relay; deep uncertain work can inherit weak settings.

## Scope

Update the canonical orchestration policy, both tool role templates, bootstrap
generation for fresh and copied repositories, specialization, and usage docs.
Keep main-chat settings, provider mappings and project setup under user control.
Do not install the machine-specific Modus/Laya router, add hosted inference,
or claim optimality or measured savings. Publication requires explicit user
authorization.

## Input contract

The lead assesses user intent, constraints, explicit overrides, actual task
complexity, uncertainty, consequence and independent responsibilities. Model
availability, effort support and required capacity come from verified tool
metadata. Missing evidence stays explicit. Roles carry responsibility/access,
not selection policy.

## Acceptance criteria

- Canonical policy chooses model and effort together and preserves overrides.
- Codex personal defaults permit Sol/Astra and adaptive low through xhigh;
  unsupported pairs cannot authorize worker dispatch.
- Trivial/coupled work stays in the main chat; parallel work has separate ownership.
- All four Codex/Claude templates preserve access and orientation without pins.
- Both EFES bootstrap modes generate/preserve the assessment protocol.
- Tool limits, reassessment, unavailable workers and unmeasured quality are explicit.
- Templates/configuration and the actual changed diff pass local structural checks.
