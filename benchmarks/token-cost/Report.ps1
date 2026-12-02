function Format-BenchmarkMetric($Value) {
    if ($null -eq $Value) { return 'N/A' }
    if ($Value -is [double] -or $Value -is [decimal]) { return $Value.ToString('0.######', [cultureinfo]::InvariantCulture) }
    [string] $Value
}

function Write-BenchmarkReport([string] $Root, $Schedule, $Rows, $Metadata) {
    $stats = Get-BenchmarkSummary $Schedule $Rows
    $graphifyProfile = $Metadata.profile -eq 'Graphify'
    $graphStats = if ($graphifyProfile) { Get-GraphifyDecision $Schedule $Rows $Metadata.tasks }
    $byKey = @{}
    foreach ($row in $Rows) { $byKey["$($row.task)/$($row.repeat)/$($row.arm)"] = $row }
    $lines = [Collections.Generic.List[string]]::new()
    $lines.Add($(if ($graphifyProfile) { "# EFES Graphify evaluation for $($Metadata.client)" } else { '# EFES token-cost and correctness benchmark' }))
    $lines.Add('')
    $lines.Add("Model $($Metadata.model), effort $($Metadata.effort), $($Metadata.cli). Budget $($Metadata.timeoutSeconds) seconds per session. Resolved backend version and live per-run token cap are unavailable.")
    $lines.Add('')
    if ($Metadata.stopReason) { $lines.Add($Metadata.stopReason); $lines.Add('') }
    $lines.Add("| Task | Repeat | Order | Arm | Status | Correct | Input | Cached | Output | Agent s | Setup s | Known reads | Grade checks | Map host / agent |")
    $lines.Add('| --- | ---: | ---: | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |')
    foreach ($slot in $Schedule) {
        $row = $byKey["$($slot.task)/$($slot.repeat)/$($slot.arm)"]
        $status = if ($row) { "$($row.status) ($($row.usageStatus))" } else { 'not run' }
        $correct = if ($row) { $row.correct } else { 'N/A' }
        $reads = if ($row.fileReadStatus -eq 'partial') { "$($row.fileReads.Count) partial" } else { 'N/A' }
        $checks = if (@($row.checks | Where-Object { $_ }).Count) {
            "$(@($row.checks | Where-Object exitCode -eq 0).Count)/$($row.checks.Count)"
        } else { 'N/A' }
        $map = if ($row) { "$($row.mapDirect) / $($row.mapOutcome)" } else { 'N/A' }
        $measurements = @($row.input, $row.cached, $row.output, $row.seconds, $row.setupSeconds) | ForEach-Object { Format-BenchmarkMetric $_ }
        $lines.Add("| $($slot.task) | $($slot.repeat) | $($slot.order) | $($slot.arm) | $status | $correct | $($measurements -join ' | ') | $reads | $checks | $map |")
    }
    $lines.Add('')
    $lines.Add('## Paired aggregates')
    $lines.Add('')
    $n = $stats.scheduledPerArm
    $lines.Add("- Correct patches were $($stats.baselinePassed)/$n baseline and $($stats.optimizedPassed)/$n optimized across the scheduled sessions, with $($stats.qualityRegressions) matched correctness regressions.")
    $lines.Add("- Total tokens (input including cached, plus output) were $(Format-BenchmarkMetric $stats.baselineTokens) baseline and $(Format-BenchmarkMetric $stats.optimizedTokens) optimized over $($stats.tokenPairs)/$n measurable pairs.")
    if ($stats.tokenPairs -and $stats.baselineTokens -gt 0) {
        $delta = [math]::Round(100 * ($stats.optimizedTokens - $stats.baselineTokens) / $stats.baselineTokens, 2)
        $lines.Add("- Relative token change was $delta% (optimized minus baseline, divided by baseline).")
    }
    $lines.Add("- Both-correct subset totals were $(Format-BenchmarkMetric $stats.passingBaselineTokens) and $(Format-BenchmarkMetric $stats.passingOptimizedTokens) over $($stats.passingTokenPairs)/$n pairs.")
    $lines.Add("- Uncached input plus output was $(Format-BenchmarkMetric $stats.baselineUncachedOutput) and $(Format-BenchmarkMetric $stats.optimizedUncachedOutput) over $($stats.cachePairs)/$n pairs. Cache warmth can carry between fresh sessions.")
    $lines.Add("- Agent wall time was $(Format-BenchmarkMetric $stats.baselineSeconds) s and $(Format-BenchmarkMetric $stats.optimizedSeconds) s over $($stats.wallPairs)/$n pairs, excluding copy, setup and grading.")
    if ($Metadata.rates) {
        $r = $Metadata.rates
        $lines.Add("- Estimated model cost was $(Format-BenchmarkMetric $stats.baselineProjectedCost) and $(Format-BenchmarkMetric $stats.optimizedProjectedCost) $($r.currency) over $($stats.costPairs)/$n pairs. $($r.date) rates per million are input $($r.input), cached $($r.cached), output $($r.output). Source $($r.source). Estimates exclude subscription billing.")
    } else {
        $lines.Add('- Currency cost is unavailable. No matching rate card was supplied, and subscription billing is separate from model token telemetry.')
    }
    $lines.Add('')
    $lines.Add('## Setup and interpretation')
    $lines.Add('')
    if ($null -ne $Metadata.preparationSeconds) {
        $lines.Add("- Harness preparation was $($Metadata.preparationSeconds) s including $($Metadata.dependencySeconds) s for dependency handling ($($Metadata.dependencyMode)). The fixture setup was local and used zero model tokens.")
    }
    foreach ($arm in @('baseline','optimized')) {
        $armRows = @($Rows | Where-Object { $_.arm -eq $arm -and $null -ne $_.setupSeconds })
        if (-not $armRows.Count) { continue }
        $setup = ($armRows | Measure-Object setupSeconds -Sum).Sum
        $builds = @($armRows | Where-Object { $null -ne $_.mapSetupSeconds })
        $map = if ($builds.Count) { ($builds | Measure-Object mapSetupSeconds -Sum).Sum } else { 0 }
        $avg = [math]::Round(($setup - $map) / $armRows.Count, 3)
        $copies = ($armRows | Measure-Object copySeconds -Sum).Sum
        $lines.Add("- $arm copy overhead was $(Format-BenchmarkMetric $copies) s and context setup was $(Format-BenchmarkMetric $setup) s over $($armRows.Count)/$n arms. Non-index setup averaged $avg s. Index builds consumed $(Format-BenchmarkMetric $map) s across $($builds.Count) attempts.")
        if ($builds.Count) {
            $perIndex = $map / $builds.Count
            $lines.Add("  A $([math]::Round($perIndex, 3)) s index build contributes $([math]::Round($perIndex / 10, 3)) s per task when reused ten times without refresh. This is a scenario, based on the observed mean build time.")
            $comparableWall = $stats.wallPairs -eq $n -and $stats.baselinePassed -eq $n -and $stats.optimizedPassed -eq $n
            if ($graphifyProfile -and $comparableWall -and $stats.baselineSeconds -gt $stats.optimizedSeconds) {
                $breakEven = [math]::Ceiling($perIndex * $n / ($stats.baselineSeconds - $stats.optimizedSeconds))
                $lines.Add("  The estimated cold-build break-even is $breakEven tasks at the observed mean wall-time saving, assuming reuse without refresh.")
            } elseif ($graphifyProfile -and $comparableWall) {
                $lines.Add('  The matched session times show no wall-time saving to recover the cold-build cost.')
            }
        }
    }
    if ($Metadata.preflight) {
        $lines.Add("- Live smoke checks were excluded from task totals and consumed $($Metadata.preflight.input) input tokens ($($Metadata.preflight.cached) cached) and $($Metadata.preflight.output) output tokens across $($Metadata.preflight.completedTurns) completed turns. Ready-map preflight was $($Metadata.preflight.mapOutcome).")
    }
    if ($Metadata.workspaceProbe) {
        $probe = $Metadata.workspaceProbe
        $lines.Add("- Workspace preflight used $($Metadata.windowsSandbox) and confirmed write=$($probe.writeVerified), test command=$($probe.testVerified), host index=$($probe.mapHost), in-agent index=$($probe.usage.mapOutcome). Its separate model usage was $(Format-BenchmarkMetric $probe.usage.input) input, $(Format-BenchmarkMetric $probe.usage.cached) cached and $(Format-BenchmarkMetric $probe.usage.output) output. Local setup took $($probe.contextSeconds) s and the session took $($probe.wallSeconds) s.")
    }
    $ready = @($Rows | Where-Object { $_.arm -eq 'optimized' -and $_.mapExpected -eq 'ready' -and $_.mapOutcome -eq 'hit' }).Count
    if ($graphifyProfile) {
        $r = $graphStats.ready
        $lines.Add("- Ready-map hits followed by owning-source verification were $($graphStats.readyHits)/$($r.scheduledPerArm). Expected stale or absent fallbacks followed by source search were $($graphStats.expectedFallbacks)/$($n - $r.scheduledPerArm). Observed baseline graph accesses were $($graphStats.contaminated). Identical paired source and prompt fingerprints were $($graphStats.matchedInputs)/$n.")
        $lines.Add("- Ready-map token totals were $(Format-BenchmarkMetric $r.baselineTokens) baseline and $(Format-BenchmarkMetric $r.optimizedTokens) indexed over $($r.tokenPairs)/$($r.scheduledPerArm) measurable pairs.")
        $queries = @($Rows | Where-Object { $null -ne $_.mapQuerySeconds })
        if ($queries.Count) {
            $mean = [math]::Round(($queries | Measure-Object mapQuerySeconds -Average).Average, 3)
            $lines.Add("- Host query and wrapper validation averaged $mean s across $($queries.Count) probes. In-client command duration is unavailable.")
        }
        $lines.Add('- Observed file reads omit automatic instruction loading and indirect reads.')
    } else {
        $lines.Add("- Successful in-agent ready-map queries were $ready/$(@($Schedule | Where-Object { $_.arm -eq 'optimized' -and $_.task -eq 'click-defaults' }).Count) scheduled ready-map attempts. Host validation does not establish in-agent savings.")
        $lines.Add('- File reads are command-trace observations. Automatically injected files, indirect reads and unsupported command forms can be missing. The resume fixture reuses prepared milestone facts and excludes live checkpoint generation.')
    }
    $lines.Add('- The model, account, client, task sample and observed permission path limit generalization.')
    $lines.Add('')
    $lines.Add('## Recommendation')
    $lines.Add('')
    if ($graphifyProfile) {
        $stats | Add-Member NoteProperty graphify $graphStats
        $stats.recommend = $graphStats.recommend
        if ($graphStats.recommend) { $lines.Add('Go for optional use with this client on the measured task mix. Repeat on a larger sample before broad rollout.') }
        else { $lines.Add('No-go for rollout on this evidence. The complete comparison did not demonstrate every required correctness, fallback, live-hit, and token criterion.') }
    }
    elseif ($stats.recommend -and $ready -gt 0) { $lines.Add('The sample clears the correctness and token guardrails. Repeat under a larger task mix before broad rollout.') }
    elseif ($stats.recommend) { $lines.Add('The observed workflow clears the correctness and token guardrails. Treat the result as fallback-only evidence and verify successful in-agent index queries before rolling out the Graphify path.') }
    else { $lines.Add('Do not roll out on this evidence. The required complete paired token reduction and correctness guardrails were not both demonstrated.') }
    $lines | Set-Content -LiteralPath (Join-Path $Root 'summary.md') -Encoding utf8NoBOM
    $stats | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $Root 'summary.json') -Encoding utf8NoBOM
}
