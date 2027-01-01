# EVREN worker (archived)

On hold since 2027-01-01. Keep this prototype out of routing, installation, indexing and CI until the owner explicitly requests reactivation. The original contract below is historical.

To resume development, restore the crate to `tools/evren-worker/`, move this contract to `docs/features/evren-worker.md`, update the links and restore the two CI checks from commit `3cec4ad`. Validate the mocked tests before considering any live integration. See [ADR-0026](../../docs/architecture/adr/0026-evren-worker.md).

## Contract

Head Ants owns worker selection and keeps the owner's selected model. The adapter can serve one text-only summarization job per approved task at a new worker boundary with an available slot. The existing native and CLI routes retain their defaults and permissions. EVREN remains disabled and has no live transport or verified provider entry in this checkout.

For Codex, normalize the native metered short window using the active account and model's verified bucket, sample time, duration and reset. Consider an offer only when the entire possible remaining range is below 40%. Treat 40% and unknown, expired, stale or ambiguously rounded samples as ineligible. Confirm an eligible provider and worker before offering. Head Ants shows the window, remaining quota, task, and exact outgoing brief. Claim the quota window before asking, including on decline. A new task-specific owner request may authorize an eligible job at any quota.

Bind a single-use authorization to the exact task, brief, and model. Keep the pilot synthetic/public only. Any expansion to private material requires verified provider data terms and separate scoped consent. Read the API key from a local secret store or inject it through `EVREN_API_KEY`; keep it out of process arguments, prompts, and logs.

The transport contract uses one bounded, non-streaming request to the official Chat Completions endpoint. Select a verified exact model at high effort, with EVREN tools disabled and with no client tools. Reject unverified terms, account entitlement, model capability, paid spillover, missing credentials, insufficient included allowance or unknown pricing. Stop after the first transport or response error and check the returned model and usage. Head Ants treats the text as untrusted.

## Local checks and live gate

Run `cargo test --offline --manifest-path tools/evren-worker/Cargo.toml`. Fixtures exercise quota precision, stale data, duplicate and declined offers, explicit manual use, single-use exact-scope approval, and zero inference sends on rejected preflight. The transport is mocked. Prompt and attempt state is currently scoped to one coordinator instance. No primary quota read or provider request is needed for these checks.

Enabling a live route requires owner approval and current evidence for provider terms, prompt and response handling and retention, account-filtered model and high-effort support, included credit entitlement and a provider-side control that prevents paid usage. A budget estimate or API key alone is insufficient. Verify the active native quota adapter and persistent prompt arbitration before wiring it to a host. Do not reuse the existing inclusive, credit-priced local executor for this route.

After those checks, run one explicitly approved synthetic summary and report the exact text sent, actual model, usage, credit change and outcome. To roll back, keep the live transport unregistered and remove only EVREN-specific local state. No starter or host configuration migration is needed.
