$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../benchmarks/token-cost/Benchmark.ps1"
. "$PSScriptRoot/../benchmarks/token-cost/Codex.ps1"

function Assert($Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}

$trace = @(
    '{"type":"item.completed","item":{"type":"command_execution","command":"rg -n foo scripts/app.ps1","aggregated_output":"5:foo","exit_code":0}}'
    '{"type":"item.completed","item":{"type":"command_execution","command":"Get-Content -LiteralPath tests/Test-Efes.ps1","aggregated_output":"test text","exit_code":0}}'
    '{"type":"item.completed","item":{"type":"command_execution","command":"& .agents/skills/efes-code-map/Query-CodeMap.ps1 -Query Context","aggregated_output":"src/click/core.py:169 Context","exit_code":0,"status":"completed"}}'
    '{"type":"turn.completed","usage":{"input_tokens":100,"cached_input_tokens":80,"output_tokens":5,"reasoning_output_tokens":3}}'
)
$usage = Read-CodexTrace $trace
Assert ($usage.usageStatus -eq 'complete' -and $usage.input -eq 100 -and $usage.cached -eq 80 -and $usage.output -eq 5) 'Complete telemetry was parsed incorrectly.'
Assert ($usage.fileReads -contains 'tests/Test-Efes.ps1' -and $usage.fileReads -notcontains 'scripts/app.ps1') 'Search hits and file reads must stay distinct.'
Assert ($usage.mapOutcome -eq 'hit' -and $usage.mapProbes -eq 1) 'The ready map probe was not counted.'
Assert ($usage.testCommands.Count -eq 0) 'Reading a test file must not count as running it.'

$malformed = Read-CodexTrace @('{"type":"item.started"}','broken',$trace[-1])
Assert ($malformed.usageStatus -eq 'partial' -and $malformed.malformed -eq 1) 'Malformed JSONL must flag an otherwise observable usage total as partial.'
$missing = Read-CodexTrace @('{"type":"turn.completed","usage":{"input_tokens":12,"output_tokens":3}}')
Assert ($missing.usageStatus -eq 'cache-missing' -and $null -eq $missing.cached -and $missing.input -eq 12) 'Missing cache telemetry must stay null.'
$none = Read-CodexTrace @('{"type":"turn.failed"}')
Assert ($none.usageStatus -eq 'missing' -and $null -eq $none.input) 'A failed turn without counters must keep missing metrics null.'
$denial = '{"type":"item.completed","item":{"type":"command_execution","command":"Query-CodeMap.ps1","aggregated_output":"blocked by policy","exit_code":-1,"status":"declined"}}'
Assert ((Read-CodexTrace @($denial)).mapOutcome -eq 'denied') 'An execution policy denial must remain visible.'
$stale = '{"type":"item.completed","item":{"type":"command_execution","command":"Query-CodeMap.ps1","aggregated_output":"Map is stale or its freshness is unknown. Use targeted source search.","exit_code":1}}'
Assert ((Read-CodexTrace @($stale)).mapOutcome -eq 'stale') 'A stale map result must remain visible.'

$tasks = @([pscustomobject]@{ id = 'a' }, [pscustomobject]@{ id = 'b' })
$schedule = @(Get-BenchmarkSchedule $tasks)
Assert ($schedule.Count -eq 8 -and $schedule[0].arm -eq 'baseline' -and $schedule[2].arm -eq 'optimized') 'The schedule must counterbalance order within each task.'
$rows = @(
    [pscustomobject]@{ task='a'; repeat=1; arm='baseline'; status='complete'; correct=$true; input=100; output=10; cached=80; usageStatus='complete' }
    [pscustomobject]@{ task='a'; repeat=1; arm='optimized'; status='complete'; correct=$true; input=50; output=5; cached=10; usageStatus='complete' }
    [pscustomobject]@{ task='a'; repeat=2; arm='optimized'; status='timeout'; correct=$false; usageStatus='missing' }
)
$stats = Get-BenchmarkSummary $schedule $rows
Assert ((Get-BenchmarkSummary $schedule @($rows[0])).qualityRegressions -eq 0) 'An unrun optimized attempt must stay unmatched.'
Assert ($stats.scheduledPerArm -eq 4 -and $stats.optimizedPassed -eq 1 -and $stats.tokenPairs -eq 1 -and $stats.passingTokenPairs -eq 1) 'Summaries must keep the scheduled denominator and the metric denominator distinct.'
Assert ($stats.baselineTokens -eq 110 -and $stats.optimizedTokens -eq 55 -and $stats.baselineUncachedOutput -eq 30 -and $stats.optimizedUncachedOutput -eq 45) 'Totals and uncached input plus output must be separate.'
Assert (-not $stats.recommend) 'Incomplete pairs must never produce a rollout recommendation.'

try {
    Assert-BenchmarkPair 'one' 'two'
    throw 'Snapshot mismatch was accepted.'
} catch {
    Assert ($_.Exception.Message -like 'Starting source mismatch*') 'The snapshot mismatch was not rejected by the guard.'
}
Assert (-not (Test-RegressionTestDelta 'efes' '+    # Assert-True test')) 'Comments cannot count as regression checks.'
Assert (Test-RegressionTestDelta 'efes' '+    Assert-True ($a -eq $b) "expected"') 'Added EFES assertions count as regression checks.'
Assert (Test-RegressionTestDelta 'click' '+    with pytest.raises(ValueError):') 'Added Click expected exceptions count as regression checks.'
Assert (-not (Test-RegressionTestDelta 'click' '-    assert False')) 'Removed assertions cannot count.'
$pwsh = (Get-Process -Id $PID).Path
$scratch = Join-Path ([IO.Path]::GetTempPath()) ('efes-runner-test-' + [Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($scratch) | Out-Null
try {
    $legacy = (Get-Command powershell.exe -CommandType Application | Select-Object -First 1).Source
    $legacyResult = Invoke-BenchmarkProcess $legacy @('-NoProfile', '-Command', 'if (-not (Get-Command Get-FileHash)) { exit 1 }') $scratch 10 @{ PSModulePath = $null }
    Assert ($legacyResult.exitCode -eq 0) 'The legacy shell must discover its own built-in modules.'
    $result = Invoke-BenchmarkProcess $pwsh @('-NoProfile', '-Command', 'Start-Sleep -Seconds 15') $scratch 1
    Assert ($result.timedOut -and $null -eq $result.exitCode) 'Timeout must stop the child and keep its exit code unavailable.'
} finally {
    [IO.Directory]::Delete($scratch)
}
'PASS benchmark telemetry, scheduling, reports, isolation guard, and timeout'
