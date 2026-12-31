# Reliable starter and evidence-based assistance

Portable installs default to Standard. Preserve pre-profile installations as Full and keep pinned bootstrap wiring independent. Build one ordered file plan before writes. Return exact SHA-256 changes, plan identity, conflicts and readiness separately. Stop stale approved plans. Never delete unowned content during removal.

Use private local evidence for memory and routing. A changed dependency invalidates a fact. Treat impact and test suggestions as hints, require explicit model availability and permissions, and label incomplete host evidence unknown. Existing benchmark results remain the source of measured savings.

Acceptance covers preview parity, reversible updates, exclusions, repeat installs, changed dependencies, bounded context, missing client evidence, routing limits and conservative test fallback. No publishing or downstream rollout.

## Working with evidence

Use a reviewed, current efesmap binary and the matching project wrappers. The installer distributes wrappers. Build the binary separately with `scripts/Install-EfesMap.ps1`. Existing binaries can still answer ordinary queries. Run the following in the target checkout after reviewing it.

```powershell
$map = '.agents/skills/efes-code-map'
& "$map/Update-CodeMap.ps1"
$query = "$map/Query-CodeMap.ps1"
$request = @{ diff=$true; task='review'; budget=6000; reads=@('README.md') }
$advice = & $query -Operation advise -Query ($request | ConvertTo-Json -Compress)
$advice | Format-List selected,deferred,tests,broaden,duplicates,estimate,evidence_ids
```

Outside Git or for a focused change, replace `diff` with `files=@('src/main.rs')`. Git mode uses tracked changes against HEAD and untracked nonignored files. Inputs are project-relative and use forward slashes. Refresh after adding files or changing ignore rules. Full refresh checks file contents and reuses indexed symbols, links and caller names for unchanged files. Daily refresh checks metadata for same-day drift. Use a full refresh after metadata-preserving edits.

The context estimate uses UTF-8 bytes divided by three, rounded up per source or note. It covers the suggested files and note text only. `reads` identifies already-read paths. No client activity is intercepted. Advice follows lexical imports and calls for up to five hops with at most 128 input paths and 256 affected paths. Tests are candidate paths. Check the source and appropriate test runner. Honor `broaden` and use full checks when dynamic dependencies, new files, code generation or cross-language calls could matter.

### Local notes

```powershell
$record = @{
    id='shell-compat'; kind='failure'; files=@('scripts/Apply-Efes.ps1')
    note='An implicit empty PowerShell result serialized differently on 5.1.'
    retry='Recheck after changing manifest serialization.'; ttl_days=90
}
& $query -Operation remember -Query ($record | ConvertTo-Json -Compress)
& $query -Operation recall -Query 'shell-compat'
& $query -Operation forget -Query 'shell-compat'
```

Use these example paths in EFES or replace them with actual indexed project files. Each record requires a short ID, kind, note and one to twenty indexed dependencies. Kinds include fact, assumption, preference, decision, failure, task and outcome. Failure records require a retry condition. An existing ID is replaced. A zero TTL disables age expiry. Treat every note as an observation requiring verification. Matching file hashes establish freshness only.

The store is scoped by checkout and branch, under the private map directory. Detached HEAD uses its revision. Outside Git the checkout is the scope. Data is local plaintext. Never put secrets, chat transcripts or personal customer data in a record. The store holds up to 256 records. Recall returns up to twelve matching current records and the stale IDs. A changed, missing or expired dependency removes a record from active advice. Keep durable team decisions in tracked project notes.

For interruptions use `Checkpoint.ps1 -Action Save -Task repair -Objective 'Repair startup' -Completed 'Reproduced' -Verified 'Unit test' -Blockers 'Fixture missing' -Next 'Add fixture' -Files AGENTS.md`. Resume reports changed referenced files and revision drift. Check unrelated working tree edits separately. Finish by task ID.

### Routing and evaluation

The main agent stays in control. Only pass `delegation=true` when the user and host permit delegation. Use the actual live model and effort catalog. Supply eligible candidate objects with `name`, `tier` (terra, sol or astra), `effort` and numeric `cost` in the same integer units as `overhead` and optional `max_cost`. No provider is contacted. The request task can be lookup, implementation, review, diagnosis or architecture. Missing permission or eligible candidates returns main.

Outcome notes additionally carry task, model and a Boolean success, with optional tokens and seconds. Use a distinct ID per attempt. Selection considers changed-file count, impact size, task, cost and current same-task outcomes. Three or more observations with fewer than half successful exclude a candidate. The history output aggregates observed runs, wins, tokens and seconds. Estimates never authorize a purchase or change the current chat.

The existing [paired benchmark](./token-cost-benchmark.md) reports median per-pair savings on correct tasks with positive measurements. `targetsMet` requires complete measurements, the existing correctness and aggregate savings guardrails, median token savings of at least 20% and median elapsed-time savings of at least 15%. Synthetic data tests the calculations only.
