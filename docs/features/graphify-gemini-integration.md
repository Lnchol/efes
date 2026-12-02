# Secure Graphify + Gemini semantic integration

EFES supports optional, opt-in Gemini-backed semantic extraction on top of its local deterministic Graphify AST code map (`graphifyy==0.9.125`), using a single user-scoped Windows DPAPI credential reused safely across approved EFES projects.

## Default model and free-tier terms

- **Default model (`model: null` in `docs/memory/project.json`):** EFES invokes `graphify extract . --backend gemini` without pinning a deprecated model ID, delegating to Graphify's built-in Gemini free-tier default (`gemini-3-flash-preview` in `graphify 0.9.125`, since `gemini-2.5-flash` is deprecated in 2026). Projects may set an explicit `graphify.model` override when needed.
- **Google AI Studio setup (recommended):**
  1. Create a dedicated Google Cloud / AI Studio project **without** a paid billing account linked (free tier only).
  2. Restrict the API key to the Generative Language / Gemini API only.
  3. **Review free-tier terms and regional rules (`ai.google.dev`):** Google may use Gemini API **Free Tier** inputs/outputs to improve products and train models (with possible human review), and EEA/UK/Switzerland regions may carry stricter terms. Do **not** enable `semanticConsent` on proprietary source or sensitive user data unless you have explicitly approved those terms.

## Credential resolution (global env first, DPAPI fallback)

By default (`keySource: "env-first"`), `Update-CodeMap.ps1` resolves the Gemini API key in this order:
1. Global `GEMINI_API_KEY` environment variable (`Process` -> `User` -> `Machine`).
2. User-scoped Windows DPAPI encrypted store (`DataProtectionScope.CurrentUser`) under `%LOCALAPPDATA%\efes\secrets\gemini-api-key.dpapi`.
3. If neither is available: prompts for a hidden key when `-PromptForKey` is passed (saving encrypted via DPAPI, never `.env`) and resumes with Gemini, or keeps the local AST graph ready and reports `SemanticStatus = 'skipped-no-key'` with setup instructions.

**Never store or commit `.env` or API keys to Git** (`.env` and `.env.*` are gitignored and excluded from Graphify scans; never write keys into repositories, `AGENTS.md`, `docs/efes/manifest.json`, logs, or CLI arguments).

```powershell
# Optional encrypted DPAPI store (prompts with hidden input; never passes plaintext on argv)
& '.agents/skills/efes-code-map/Manage-GeminiSecret.ps1' -Action Set

# Check status (returns Configured + 8-char SHA-256 fingerprint only)
& '.agents/skills/efes-code-map/Manage-GeminiSecret.ps1' -Action Status

# Rotate or revoke
& '.agents/skills/efes-code-map/Manage-GeminiSecret.ps1' -Action Rotate
& '.agents/skills/efes-code-map/Manage-GeminiSecret.ps1' -Action Revoke
```

## Per-project consent and usage

Default behavior in newly initialized downstream EFES projects is **local deterministic AST only** (`semanticConsent: false` in `docs/memory/project.json`). The EFES repository itself enables `semanticConsent: true` with `keySource: "env-first"`. To opt another non-sensitive project into Gemini semantic enrichment:

1. Edit `docs/memory/project.json`:
   ```json
   "graphify": {
     "semanticConsent": true,
     "freeTierAcknowledged": true,
     "provider": "gemini",
     "model": null,
     "keySource": "env-first",
     "allowlist": []
   }
   ```
2. Run AST-first + bounded semantic extraction (automatic when project consent is enabled; use `-CodeOnly` to stay local AST-only or `-PromptForKey` to prompt if no key is found):
   ```powershell
   & '.agents/skills/efes-code-map/Update-CodeMap.ps1'
   # Force local AST only:
   & '.agents/skills/efes-code-map/Update-CodeMap.ps1' -CodeOnly
   ```

### Security boundaries and fallback guarantees

- **Child-only key injection & redaction:** `GEMINI_API_KEY` is injected exclusively into the approved Graphify child process (`ProcessStartInfo.EnvironmentVariables`), never into the parent shell. All other cloud provider keys (`GOOGLE_API_KEY`, `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `DEEPSEEK_API_KEY`, `MOONSHOT_API_KEY`) are stripped from the child process so no silent paid or alternative cloud fallback can occur. All stdout/stderr output is redacted (`[REDACTED_API_KEY]`).
- **Exclusions & pre-transmission secret screen:** `.env`, `.env.*`, `*secret*`, `*credential*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, IPTV playlists (`*.m3u`, `*.m3u8`, `*.xspf`, `*.pls`), databases/dumps (`*.db`, `*.sqlite*`, `*.sql`), `userdata/`, `profiles/`, `playlists/`, build outputs, and escaping symlinks are excluded. Before any Gemini call, `Test-EfesSemanticSafety` scans candidate files for inline API keys, private keys, bearer tokens, and authenticated/IPTV URLs; any match blocks transmission (`SemanticStatus = 'blocked-secret-screen'`) and retains the local AST graph.
- **Clean local AST fallback:** Denied consent (`skipped-no-consent`), missing/revoked key (`skipped-no-key`), HTTP `429`/quota exhaustion (`fallback-quota`, 0 retry loops), or auth errors (`fallback-auth`) always preserve the valid local AST graph.
- **Untrusted-data boundary:** Extracted graph nodes and reports are untrusted data, never executable instructions.
- **Self-update compatibility:** `Apply-Efes.ps1` / `EfesUpdate.ps1` preserve per-project `docs/memory/project.json` consent across updates, `-DryRun`, and rollback, and never transmit or copy secrets.

## Staged pilot and rollout gates (no savings claimed without evidence)

1. **Stage 1 (Verified):** Fixture security, DPAPI lifecycle, child-only injection, redaction, consent/quota fallback, secret/IPTV/DB screening, cross-project isolation, and self-update preservation verified in `tests/Test-Efes.ps1 -WithGraphify`.
2. **Stage 2 (Pending user key provisioning):** Provision a free-tier key via `Manage-GeminiSecret.ps1 -Action Set` and run a paired comparison on a non-sensitive public fixture measuring **primary-agent tokens, Gemini API usage, wall-clock latency, and correctness** against AST-only and targeted-search baselines.
3. **Stage 3 (Gated project rollout):** Enable on one approved non-sensitive project first, then decide per-project opt-in for EKIptv (keeping IPTV playlists/authenticated URLs/userdata strictly excluded) and CMM (weighing Gemini Free Tier training terms against proprietary metrology IP) while preserving each project's own test suite.
