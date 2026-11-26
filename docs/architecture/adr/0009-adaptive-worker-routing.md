# ADR-0009: assess the task before selecting worker settings

## Status

[ADR-0011](./0011-session-verified-routing.md) supersedes this decision's model-generation defaults.

Accepted. Refines ADR-0007's fixed role pipeline and ADR-0008's unset manager
default; the four responsibilities and commit-on-demand rule remain.

## Context

The user requested smarter model/effort selection and proportional subagents,
then explicitly chose adaptive effort instead of a high-only worker floor.
Static role tiers cannot distinguish ordinary documentation from deep design,
and a mandatory four-step relay can cost more than a small direct edit.

## Decision

The top-level session assesses intent, scope, complexity, uncertainty,
consequence and independence, then verifies an eligible model/effort pair.
Explicit worker settings win; main-chat settings remain user controlled.
Codex personal defaults use Sol for bounded work and Astra for assessed deep
work, with adaptive low/medium/high/xhigh effort. Other tool mappings require
verified availability and interview confirmation. Roles provide instructions
and access without model/effort pins. Trivial and coupled work stays local;
substantial independent responsibilities can use a small parallel team.

## Consequences

The same role can receive different settings for different tasks. Missing
support metadata, absent dispatch controls and account limits stay visible.
Efes remains a portable protocol with no installed routing service or weights.
The lead must follow the policy; there is no automatic interception or evidence
of optimal cost/quality. A project needing enforced routing can authorize a
separate integration rather than inheriting a machine-specific runtime.
