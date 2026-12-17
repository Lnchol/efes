# ADR-0024 - Account-backed CLI Ants

Extend ADR-0023 with a CLI-first text route. Keep the same-provider check per dispatch. An owner may explicitly choose a different account for a bounded assignment before dispatch. Never change the lead or silently retry another provider. A terminal worker is an Ant and cannot start another worker.

Use the existing CLI login and a disposable working directory. Node is optional for the starter. Require machine evidence of supported settings before releasing the brief. Missing evidence leaves the route unavailable even after login. Retain native dispatch for tools and specialized input.

References checked against local help on 2026-12-16 include [Codex exec](https://developers.openai.com/codex/noninteractive/), [Claude Code flags](https://code.claude.com/docs/en/cli-reference) and [Gemini headless mode](https://geminicli.com/docs/cli/headless/). A noninteractive flag alone establishes neither account nor effort.
