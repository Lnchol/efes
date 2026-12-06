# Verify a Windows Codex project

The [pinned bootstrap](project-bootstrap.md) returns `Installation` and `Readiness` separately. Run it with `$verifyOnly = $true` after opening a new chat at the same project root. With the reviewed installer checkout available, the standalone command is:

```powershell
& '<reviewed EFES folder>/scripts/Test-EfesReady.ps1' -Path '<project root>' -ExpectedCommit '<approved SHA>'
```

`-Format Json` emits one compact schema-1 report. `-Format Object` returns the same fields as a PowerShell object. Each capability includes `Id`, `Requirement`, `Expected`, `Observed`, `Probe`, `Status`, and `NextAction`. Bundle digests summarize the ordered path/hash pairs in the active `.agents/skills/` layout. Handoff digests identify the decoded project content without printing it.

| Capability | Requirement | Evidence |
| --- | --- | --- |
| EFES release | Required | Read-only pinned `Apply-Efes.ps1 -Mode Check` and the installed receipt's commit, version, and ref |
| Project rules and handoff | Required | Pinned rule digest, actual root `AGENTS.md` in an ephemeral Codex prompt preview, and readable handoff files with a matching project profile |
| Bundled repo skills | Required when selected, with the three task-specific design advisors optional | Pinned active-layout digests and enabled, exact repo paths from native `skills/list` with a forced reload |
| Codex runtime and sign-in | Required when applicable | Native CLI version, stdio initialization, and `account/read` with token refresh disabled |
| Active Codex chat | Required | Native `thread/read` matches the target root and proves the chat started after installed rules, skills, and the receipt |
| Graphify | Required when opted in and selected by the profile | Local version probe and the pinned read-only query wrapper returning a source hit for an exact node ID. The probe reads graphs up to 8 MiB. |
| Claude instruction import and excluded components | Profile-dependent or not applicable | Visible in the report. An enabled repo copy of an excluded skill is a selection conflict. |

The Codex metadata probe, prompt preview, and Graphify subprocesses have deadlines. The preview disables hooks and MCP servers for its child process. It inspects the startup rules in a fresh native context. The active chat check separately verifies the project root and freshness. A chat created in the same recorded second as an installation is treated as stale. The verifier emits local observations and never sends a model turn or requests login or token refresh. Probe stdout, stderr, account details, instructions, and chat identifiers stay out of the report. [Codex app-server protocol](https://learn.chatgpt.com/docs/app-server) · [Prompt preview](https://learn.chatgpt.com/docs/developer-commands#codex-debug-prompt-input)

| Status | Exit | Meaning |
| --- | --- | --- |
| `READY` | `0` | Every required row passed. Optional failures remain visible. |
| `NOT READY` | `1` | At least one required row is blocked, mismatched, conflicted, or failed. Follow its next action. |
| `RESTART REQUIRED` | `2` | The other required checks passed, and the active chat requires a new start. Open a new Codex chat at the same root and verify again. |

The bootstrap includes the readiness exit code in its result. When launching the standalone verifier as a script, its process exit code matches the table. The acceptance fixtures exercise both success and failure with controlled Codex responses. Their `EvidenceSource` is `fixture`. Native checks report `codex-native` and require the Codex installation that owns the active chat.

Abridged success and failure examples from the controlled cases:

```json
{"Status":"READY","ExitCode":0,"EvidenceSource":"fixture","Capabilities":[{"Id":"runtime:codex-chat","Requirement":"required","Status":"PASS","Observed":"fresh chat at this root"}]}
```

```json
{"Status":"NOT READY","ExitCode":1,"EvidenceSource":"fixture","Capabilities":[{"Id":"runtime:codex-auth","Requirement":"required","Status":"BLOCKED","Observed":"unconfirmed","NextAction":"Check sign-in in Codex and rerun verification."}]}
```
