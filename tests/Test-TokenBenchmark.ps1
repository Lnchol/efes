$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../benchmarks/token-cost/Benchmark.ps1"
. "$PSScriptRoot/../benchmarks/token-cost/Codex.ps1"

function Assert($Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}

$graphifyManifest = Get-Content -LiteralPath "$PSScriptRoot/../benchmarks/token-cost/graphify-manifest.json" -Raw | ConvertFrom-Json
Assert ($graphifyManifest.graphifyVersion -eq '0.9.120') 'The Graphify profile must pin the evaluated release.'
Assert (@($graphifyManifest.tasks | Where-Object map -eq 'ready').Count -eq 2) 'The Graphify profile requires one ready task per repository.'
. "$PSScriptRoot/../benchmarks/token-cost/Claude.ps1"
. "$PSScriptRoot/../benchmarks/token-cost/Graphify.ps1"

$claudeTrace = @(
    '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"r","name":"Read","input":{"file_path":"src/click/core.py"}},{"type":"tool_use","id":"m","name":"Bash","input":{"command":"pwsh -File .agents/skills/efes-code-map/Query-CodeMap.ps1 -Query Context"}}]}}'
    '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"r","content":"1: source"},{"type":"tool_result","tool_use_id":"m","content":"src/click/core.py:169 Context"}]}}'
    '{"type":"result","subtype":"success","usage":{"input_tokens":20,"output_tokens":5,"cache_read_input_tokens":80,"cache_creation_input_tokens":30}}'
)
$claudeUsage = Read-ClaudeTrace $claudeTrace 'C:/scratch/repo'
Assert ($claudeUsage.usageStatus -eq 'complete' -and $claudeUsage.input -eq 130 -and $claudeUsage.cached -eq 80 -and $claudeUsage.output -eq 5) 'Claude input must include cache reads and creation exactly once.'
Assert ($claudeUsage.mapProbes -eq 1 -and $claudeUsage.mapOutcome -eq 'hit' -and $claudeUsage.fileReads -contains 'src/click/core.py') 'Claude must report observed wrapper and source reads.'
Assert ((Read-ClaudeTrace ($claudeTrace + 'broken') 'C:/scratch/repo').usageStatus -eq 'partial') 'Malformed Claude telemetry must stay partial.'
Assert ((Read-ClaudeTrace @($claudeTrace[0]) 'C:/scratch/repo').usageStatus -eq 'missing') 'A missing Claude result must stay missing.'
$deniedClaude = $claudeTrace[1].Replace('src/click/core.py:169 Context','Permission denied').Replace('"tool_use_id":"m",','"tool_use_id":"m","is_error":true,')
Assert ((Read-ClaudeTrace @($claudeTrace[0],$deniedClaude,$claudeTrace[2]) 'C:/scratch/repo').mapOutcome -eq 'denied') 'Claude query permission denials must be visible.'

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
$wrapperRead = '{"type":"item.completed","item":{"type":"command_execution","command":"Get-Content .agents/skills/efes-code-map/Query-CodeMap.ps1","aggregated_output":"Map is stale","exit_code":0}}'
Assert ((Read-CodexTrace @($wrapperRead)).mapProbes -eq 0) 'Reading wrapper source must never simulate a probe.'
$compound = '{"type":"item.completed","item":{"type":"command_execution","command":"& ./Query-CodeMap.ps1 -Query Context; & ./Query-CodeMap.ps1 -Query Group","aggregated_output":"src/click/core.py:169 Context\nsrc/click/core.py:175 Group","exit_code":0}}'
Assert ((Read-CodexTrace @($compound)).mapProbes -eq 2) 'Count both wrapper invocations in compound commands.'
$mixedOutput = '{"type":"item.completed","item":{"type":"command_execution","command":"& ./Query-CodeMap.ps1 -Query Context; rg -n Context src/click/core.py","aggregated_output":"No useful graph match. Use targeted source search.\nsrc/click/core.py:169 Context","exit_code":0}}'
Assert ((Read-CodexTrace @($mixedOutput)).mapOutcome -ne 'hit') 'Search output must never turn a wrapper miss into a hit.'
Assert (-not (Read-CodexTrace @($trace[0],$trace[2])).mapFirst) 'A probe after existing symbol search is outside the indexed protocol.'
Assert ((Read-CodexTrace @($trace[2],$trace[0])).mapPaths -contains 'src/click/core.py') 'Retain the paths actually returned by the wrapper.'
$wrapperRead = '{"type":"item.completed","item":{"type":"command_execution","command":"Get-Content .agents/skills/efes-code-map/Query-CodeMap.ps1","aggregated_output":"Map is stale","exit_code":0}}'
Assert ((Read-CodexTrace @($wrapperRead)).mapProbes -eq 0) 'Reading wrapper source must never simulate a probe.'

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

$graphSchedule = @(Get-BenchmarkSchedule $graphifyManifest.tasks)
foreach ($task in $graphifyManifest.tasks) { $task | Add-Member NoteProperty files @('source.ps1') }
$graphRows = foreach ($slot in $graphSchedule) {
    $state = ($graphifyManifest.tasks | Where-Object id -eq $slot.task).map
    $isIndex = $slot.arm -eq 'optimized'
    [pscustomobject]@{
        task=$slot.task; repeat=$slot.repeat; arm=$slot.arm; correct=$true; usageStatus='complete'; output=5
        input=if ($isIndex) { 40 } else { 100 }; graphAccess=$isIndex; mapExpected=$state; mapProbes=[int]$isIndex
        mapFirst=$isIndex; mapPaths=@('source.ps1'); verifiedPaths=@('source.ps1'); directGraphAccess=$false
        sourceTree='same-tree'; promptSha256='same-prompt'
        mapOutcome=if ($isIndex) { @{ready='hit'; stale='stale'; absent='unavailable'}[$state] } else { 'not-attempted' }
    }
}
Assert ((Get-GraphifyDecision $graphSchedule $graphRows $graphifyManifest.tasks).recommend) 'Correct, savings-producing ready and fallback trials must qualify.'
$baselineRow = $graphRows | Where-Object arm -eq 'baseline' | Select-Object -First 1
$baselineRow.graphAccess = $true
Assert (-not (Get-GraphifyDecision $graphSchedule $graphRows $graphifyManifest.tasks).recommend) 'Baseline graph access must invalidate rollout evidence.'
$baselineRow.graphAccess = $false
$readyRow = $graphRows | Where-Object mapOutcome -eq 'hit' | Select-Object -First 1
$readyRow.mapOutcome = 'denied'
Assert (-not (Get-GraphifyDecision $graphSchedule $graphRows $graphifyManifest.tasks).recommend) 'A blocked ready map must never qualify as a successful Graphify integration.'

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
    . "$PSScriptRoot/../benchmarks/token-cost/Fixture.ps1"
    $git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
    [IO.File]::WriteAllText((Join-Path $scratch 'source.txt'), "old`n")
    $patchPath = Join-Path $scratch 'sample.patch'
    [IO.File]::WriteAllText($patchPath, (@('diff --git a/source.txt b/source.txt','--- a/source.txt','+++ b/source.txt','@@ -1 +1 @@','-old','+new','') -join "`r`n"))
    Invoke-BenchmarkPatch $patchPath $scratch
    Assert ([IO.File]::ReadAllText((Join-Path $scratch 'source.txt')) -ceq "new`n") 'CRLF patches must apply to the LF fixture source.'
    [IO.File]::WriteAllText((Join-Path $scratch 'commands.py'), "assert True`n")
    & {
        function Invoke-Checked($File, $Argv, $Directory) {
            if ($Argv -contains '--name-only') { return "source.txt`ncommands.py" }
            if ($Argv -contains '--unified=0') { return '+    assert True' }
        }
        $task = [pscustomobject]@{ repo='click'; files=@('source.txt','defaults.py'); alternateTests=@('commands.py') }
        $scope = Get-CandidateScope $task $scratch ([pscustomobject]@{ paths=@{} })
        Assert ($scope.valid -and $scope.files[1] -eq 'commands.py') 'A declared equivalent test location should be graded.'
    }
    $legacy = (Get-Command powershell.exe -CommandType Application | Select-Object -First 1).Source
    $legacyResult = Invoke-BenchmarkProcess $legacy @('-NoProfile', '-Command', 'if (-not (Get-Command Get-FileHash)) { exit 1 }') $scratch 10 @{ PSModulePath = $null }
    Assert ($legacyResult.exitCode -eq 0) 'The legacy shell must discover its own built-in modules.'
    $result = Invoke-BenchmarkProcess $pwsh @('-NoProfile', '-Command', 'Start-Sleep -Seconds 15') $scratch 1
    Assert ($result.timedOut -and $null -eq $result.exitCode) 'Timeout must stop the child and keep its exit code unavailable.'
} finally {
    [IO.File]::Delete((Join-Path $scratch 'sample.patch'))
    [IO.File]::Delete((Join-Path $scratch 'source.txt'))
    [IO.File]::Delete((Join-Path $scratch 'commands.py'))
    [IO.Directory]::Delete($scratch)
}
'PASS benchmark telemetry, scheduling, reports, isolation guard, and timeout'
