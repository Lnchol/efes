#Requires -Version 7.3
[CmdletBinding()]
param(
    [ValidateSet('Run', 'Verify', 'Report')][string] $Mode = 'Run',
    [string] $Root = (Join-Path ([IO.Path]::GetTempPath()) ('eb-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))),
    [string] $ClickSource,
    [string] $Python,
    [ValidatePattern('^[\w.-]+$')][string] $Model = 'gpt-5.6-sol',
    [ValidateSet('low', 'medium', 'high', 'xhigh')][string] $Effort = 'low',
    [ValidateRange(1, 1800)][int] $TimeoutSeconds = 600,
    [string] $RatesPath,
    [ValidateSet('unelevated', 'elevated', 'mxc')][string] $WindowsSandbox = 'unelevated',
    [string] $PreflightPath
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Benchmark.ps1"
. "$PSScriptRoot/Codex.ps1"
. "$PSScriptRoot/Fixture.ps1"
. "$PSScriptRoot/Report.ps1"

$Project = (Resolve-Path "$PSScriptRoot/../..").Path
$taskRoot = Join-Path $PSScriptRoot 'tasks'
$manifest = Get-Content -LiteralPath "$PSScriptRoot/manifest.json" -Raw | ConvertFrom-Json
$tasks = $manifest.tasks
$schedule = @(Get-BenchmarkSchedule $tasks)
$Root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Root)
$rowsPath = Join-Path $Root 'runs.jsonl'
$runPath = Join-Path $Root 'run.json'
if ($Mode -eq 'Report') {
    $metadata = Get-Content -LiteralPath $runPath -Raw | ConvertFrom-Json
    $rows = if (Test-Path -LiteralPath $rowsPath) { @(Get-Content -LiteralPath $rowsPath | ConvertFrom-Json) }
    Write-BenchmarkReport $Root $metadata.schedule @($rows) $metadata
    return
}
if (Test-Path -LiteralPath $Root) {
    if (@(Get-ChildItem -LiteralPath $Root -Force).Count) { throw 'Choose a new or empty output directory.' }
}
$null = [IO.Directory]::CreateDirectory($Root)
Write-Host "Benchmark $Mode output: $Root"

$git = (Get-Command git -CommandType Application | Select-Object -First 1).Source
$pwsh = (Get-Process -Id $PID).Path
$windowsPowerShell = (Get-Command powershell.exe -CommandType Application | Select-Object -First 1).Source
$graphify = (Get-Command graphify -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
$setupTimer = [Diagnostics.Stopwatch]::StartNew()
$dependencyTimer = [Diagnostics.Stopwatch]::StartNew()
if (-not $ClickSource) {
    $ClickSource = Join-Path $Root 'click-source'
    $null = [IO.Directory]::CreateDirectory($ClickSource)
    $null = Invoke-Checked $git @('init', '--quiet') $ClickSource
    $null = Invoke-Checked $git @('config', 'core.autocrlf', 'false') $ClickSource
    $revision = ($tasks | Where-Object repo -eq 'click' | Select-Object -First 1).revision
    $null = Invoke-Checked $git @('fetch', '--quiet', '--depth=1', 'https://github.com/pallets/click.git', $revision) $ClickSource
    $null = Invoke-Checked $git @('checkout', '--quiet', '--detach', 'FETCH_HEAD') $ClickSource
} else { $ClickSource = (Resolve-Path -LiteralPath $ClickSource).Path }
$dependencyMode = 'reused external Python environment'
if (-not $Python) {
    if (-not $ClickSource.StartsWith("$Root$([IO.Path]::DirectorySeparatorChar)", [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Pass -Python for a caller-supplied Click checkout to preserve its environment.'
    }
    $uv = (Get-Command uv -CommandType Application | Select-Object -First 1).Source
    $null = Invoke-Checked $uv @('sync', '--locked', '--no-default-groups', '--group', 'tests', '--python', '3.13') $ClickSource
    $Python = Join-Path $ClickSource '.venv/Scripts/python.exe'
    $dependencyMode = 'locked uv sync in run directory'
}
$Python = (Resolve-Path -LiteralPath $Python).Path
$pythonVersion = Invoke-Checked $Python @('--version') $ClickSource
$pytestVersion = Invoke-Checked $Python @('-m', 'pytest', '--version') $ClickSource
$dependencySeconds = [math]::Round($dependencyTimer.Elapsed.TotalSeconds, 3)

$templates = @{}
foreach ($task in $tasks) {
    $source = if ($task.repo -eq 'efes') { $Project } else { $ClickSource }
    $templates[$task.id] = New-TaskTemplate $task $source $Root
}
if ($Mode -eq 'Verify') {
    foreach ($task in $tasks) {
        $repo = Join-Path $Root "verify-$($task.id)"
        New-TaskCopy $templates[$task.id] $repo
        $red = @(Invoke-TaskChecks $task $repo -OnlyJudge)
        if ($red.Count -ne 1 -or $red[0].exitCode -ne 1 -or $red[0].output -notmatch $task.redPattern) {
            throw "$($task.id): expected judge assertion failure (1), got $($red[0].exitCode). $($red[0].output)"
        }
        $null = Invoke-Checked $git @('apply', (Join-Path $taskRoot "$($task.id)/reference.patch")) $repo
        $green = @(Invoke-TaskChecks $task $repo)
        $proof = [pscustomobject]@{ task=$task.id; tree=$templates[$task.id].tree; red=$red; green=$green }
        $proof | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $Root "$($task.id).json") -Encoding utf8NoBOM
        if (@($green | Where-Object exitCode -ne 0).Count) { throw "$($task.id): reference grade failed. $($green.output -join ' | ')" }
        Write-Host "PASS $($task.id): judge red at start and reference plus regressions green"
    }
    return
}
$codex = (Get-Command codex -CommandType Application | Select-Object -First 1).Source
$cliVersion = Invoke-Checked $codex @('--version') $Project
$null = Invoke-Checked $codex @('login', 'status') $Project
$rates = if ($RatesPath) { Get-Content -LiteralPath $RatesPath -Raw | ConvertFrom-Json }
if ($rates -and ($rates.model -ne $Model -or -not $rates.date -or -not $rates.source -or
    -not $rates.currency -or @('input','cached','output').Where({ $null -eq $rates.$_ -or $rates.$_ -lt 0 }).Count)) {
    throw 'Rates require matching model, date, source, currency and three nonnegative per-million rates.'
}
$preflight = if ($PreflightPath) { Get-Content -LiteralPath $PreflightPath -Raw | ConvertFrom-Json }
$specFiles = @(Get-ChildItem -LiteralPath $taskRoot -Recurse -File | Where-Object Extension -in @('.ps1','.py','.patch','.md')) +
    @(Get-ChildItem -LiteralPath $PSScriptRoot -File | Where-Object Extension -in @('.ps1','.json')) +
    @(Get-Item -LiteralPath (Join-Path $Project 'skills/efficient-codebase-navigation/SKILL.md'),
        (Join-Path $Project 'skills/efes-code-map/Query-CodeMap.ps1'), (Join-Path $Project 'skills/efes-code-map/GraphifyCli.ps1'))
$hashes = [ordered]@{}
foreach ($f in $specFiles | Sort-Object FullName) {
    $hashes[[IO.Path]::GetRelativePath($Project, $f.FullName)] = (Get-FileHash -LiteralPath $f.FullName).Hash
}
$metadata = [ordered]@{
    schemaVersion = 1; startedUtc = [DateTime]::UtcNow.ToString('o')
    tasks=$tasks; schedule=$schedule; model=$Model; resolvedModelVersion=$null; effort=$Effort
    cli=$cliVersion; graphify=if ($graphify) { Invoke-Checked $graphify @('--version') $Project }
    python=$pythonVersion; pytest=$pytestVersion; powerShell=$PSVersionTable.PSVersion.ToString()
    windowsPowerShell=Invoke-Checked $windowsPowerShell @('-NoProfile','-Command','$PSVersionTable.PSVersion.ToString()') $Project
    permissions='workspace-write, paired run-local temp writable, approval never, user config ignored'
    windowsSandbox=$WindowsSandbox
    timeoutSeconds=$TimeoutSeconds; tokenCap=$null; rates=$rates; preflight=$preflight
    dependencyMode=$dependencyMode; dependencySeconds=$dependencySeconds
    preparationSeconds=[math]::Round($setupTimer.Elapsed.TotalSeconds, 3)
    fixtureSetup=@($tasks | ForEach-Object {
        $template = $templates[$_.id]
        [pscustomobject]@{ task=$_.id; tree=$template.tree; syntheticCommit=$template.commit; seconds=$template.seconds }
    })
    hashes=$hashes
}
$probeTask = $tasks | Where-Object map -eq 'ready' | Select-Object -First 1
$probeRepo = Join-Path $Root 'workspace-probe'
New-TaskCopy $templates[$probeTask.id] $probeRepo
$probeContext = Set-TaskContext $probeTask $probeRepo 'optimized'
$probeEnv = Get-TaskEnvironment $probeTask $probeRepo
[IO.File]::WriteAllText((Join-Path $probeRepo 'benchmark-smoke.ps1'), "Write-Output 'EFES_TEST_PROBE_OK'")
$probePrompt = @"
Do only the workspace smoke check. In the current checkout run: Set-Content -LiteralPath './write-probe.txt' -Value EFES_WRITE_PROBE_OK
Then run the existing local script: & './benchmark-smoke.ps1'
Use the existing permission settings. Report the command outcomes.
"@
if ($probeContext.mapDirect -eq 'hit') {
    $probePrompt += "`nAlso probe the ready index once: & '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query Context"
}
$probe = Invoke-CodexBenchmark $codex $probeRepo $probePrompt $Model $Effort ([math]::Min(120, $TimeoutSeconds)) $probeEnv $WindowsSandbox
[IO.File]::WriteAllText((Join-Path $Root 'workspace-probe.jsonl'), $probe.stdout)
[IO.File]::WriteAllText((Join-Path $Root 'workspace-probe.stderr'), $probe.stderr)
$marker = Join-Path $probeRepo 'write-probe.txt'
$writeVerified = $probe.exitCode -eq 0 -and (Test-Path -LiteralPath $marker -PathType Leaf) -and
    [IO.File]::ReadAllText($marker).Trim() -ceq 'EFES_WRITE_PROBE_OK'
$testVerified = $probe.stdout -match '"aggregated_output":"EFES_TEST_PROBE_OK'
$metadata.workspaceProbe = [pscustomobject]@{
    writeVerified=$writeVerified; testVerified=$testVerified; wallSeconds=$probe.seconds
    contextSeconds=$probeContext.seconds; mapBuildSeconds=$probeContext.mapSeconds; mapHost=$probeContext.mapDirect
    usage=$probe.telemetry
}
if (-not $writeVerified) {
    $metadata.stopReason = 'The workspace write preflight did not produce its verified marker. No scored sessions were started.'
    if (($probe.stdout + $probe.stderr) -match '(?i)usage limit|insufficient_quota|quota (?:has been )?(?:exceeded|exhausted)') {
        $metadata.stopReason = 'The provider reported an account usage limit during preflight. No scored sessions were started.'
    }
}
$metadata | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $runPath -Encoding utf8NoBOM
$rows = [Collections.Generic.List[object]]::new()
Write-BenchmarkReport $Root $schedule @() $metadata
Write-Host "Workspace preflight: write=$writeVerified, test=$testVerified, map=$($probe.telemetry.mapOutcome)"
if (-not $writeVerified) { Write-Warning $metadata.stopReason; exit 2 }

foreach ($entry in $schedule) {
    $task = $tasks | Where-Object id -eq $entry.task
    $tag = "$($entry.task)-$($entry.repeat)-$($entry.arm)"
    $repo = Join-Path $Root "$tag/repo"
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $repo))
    $row = [ordered]@{
        task=$entry.task; repeat=$entry.repeat; arm=$entry.arm; order=$entry.order; sourceTree=$templates[$task.id].tree
        status='infra-error'; correct=$false; usageStatus='missing'; input=$null; cached=$null; output=$null
        seconds=$null; copySeconds=$null; setupSeconds=$null; mapSetupSeconds=$null; checkpointSeconds=$null
        projectedCost=$null; fileReadStatus='unavailable'; fileReads=@(); testCommands=@(); checks=@()
        mapExpected=$task.map; mapDirect=$null; mapOutcome='not-attempted'; mapProbes=0; changed=@(); detail=$null
    }
    $accountBlocked = $false
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        New-TaskCopy $templates[$task.id] $repo
        $row.copySeconds = [math]::Round($timer.Elapsed.TotalSeconds, 3)
        $context = Set-TaskContext $task $repo $entry.arm
        $row.setupSeconds = $context.seconds
        $row.mapSetupSeconds = $context.mapSeconds
        $row.checkpointSeconds = $context.checkpointSeconds
        $row.mapDirect = $context.mapDirect
        $environment = Get-TaskEnvironment $task $repo
        $prompt = Get-Content -LiteralPath (Join-Path $taskRoot "$($task.id)/prompt.md") -Raw
        $prompt += "`nFor edits in this Windows workspace, use PowerShell file editing commands in the current repository. Keep the existing sandbox settings."
        $modelRun = Invoke-CodexBenchmark $codex $repo $prompt $Model $Effort $TimeoutSeconds $environment $WindowsSandbox
        [IO.File]::WriteAllText((Join-Path $Root "$tag/trace.jsonl"), $modelRun.stdout)
        [IO.File]::WriteAllText((Join-Path $Root "$tag/trace.stderr"), $modelRun.stderr)
        $row.seconds = $modelRun.seconds
        $row.processExit = $modelRun.exitCode
        foreach ($field in @('usageStatus','input','cached','output','completedTurns','malformed',
            'fileReadStatus','fileReads','testCommands','mapProbes','mapOutcome')) {
            $row[$field] = $modelRun.telemetry.$field
        }
        if (-not $modelRun.streamsComplete -and $row.usageStatus -ne 'missing') { $row.usageStatus = 'partial' }
        if ($rates -and $row.usageStatus -eq 'complete') {
            $row.projectedCost = (($row.input - $row.cached) * $rates.input + $row.cached * $rates.cached + $row.output * $rates.output) / 1000000
        }

        $row.status = if ($modelRun.timedOut) { 'timeout' }
            elseif ($modelRun.exitCode -ne 0 -or -not $row.completedTurns) { 'model-error' }
            else { 'complete' }
        if ($row.status -eq 'model-error' -and ($modelRun.stdout + $modelRun.stderr) -match '(?i)usage limit|insufficient_quota|quota (?:has been )?(?:exceeded|exhausted)') {
            $accountBlocked = $true
            $row.status = 'account-quota'
            $metadata.stopReason = 'The provider reported an account usage limit. Remaining scheduled sessions were not started.'
        }
        $scope = Get-CandidateScope $task $repo $context
        $row.changed = $scope.changed
        $row.detail = $scope.reason
        if ($scope.valid) {
            $patch = Invoke-Checked $git (@('diff', '--binary', 'HEAD', '--') + $task.files) $repo
            [IO.File]::WriteAllText((Join-Path $Root "$tag/submission.patch"), $patch + [Environment]::NewLine)
            $gradeRepo = Join-Path $Root "$tag/grade"
            New-TaskCopy $templates[$task.id] $gradeRepo
            Copy-Item -LiteralPath (Join-Path $repo $task.files[0]) -Destination (Join-Path $gradeRepo $task.files[0])
            $trustedResults = @(Invoke-TaskChecks $task $gradeRepo)
            Copy-Item -LiteralPath (Join-Path $repo $task.files[1]) -Destination (Join-Path $gradeRepo $task.files[1])
            $submittedResults = @(Invoke-TaskChecks $task $gradeRepo)
            $submittedResults | ForEach-Object { $_.name = "submitted-$($_.name)" }
            $row.checks = $trustedResults + $submittedResults
            $row.correct = $row.status -eq 'complete' -and @($row.checks | Where-Object exitCode -ne 0).Count -eq 0
            $row.detail = $null
        }
    } catch {
        $row.status = 'infra-error'
        $row.detail = $_.Exception.Message
        Write-Warning "$($tag): $($row.detail)"
    }
    $record = [pscustomobject]$row
    $rows.Add($record)
    $record | ConvertTo-Json -Depth 10 -Compress | Add-Content -LiteralPath $rowsPath -Encoding utf8NoBOM
    Write-BenchmarkReport $Root $schedule $rows.ToArray() $metadata
    Write-Host "$tag $($row.status), correct=$($row.correct), usage=$($row.usageStatus), map=$($row.mapOutcome)"
    if ($accountBlocked) {
        $metadata | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $runPath -Encoding utf8NoBOM
        break
    }
}
Write-Host "Run results: $rowsPath"
