#Requires -Version 7.3
[CmdletBinding()]
param(
    [ValidateSet('Run', 'Verify', 'Report')][string] $Mode = 'Run',
    [ValidateSet('Context', 'Graphify')][string] $Profile = 'Context',
    [ValidateSet('Codex', 'Claude')][string] $Client = 'Codex',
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
. "$PSScriptRoot/Claude.ps1"
. "$PSScriptRoot/Fixture.ps1"
. "$PSScriptRoot/Graphify.ps1"
. "$PSScriptRoot/Report.ps1"

$Project = (Resolve-Path "$PSScriptRoot/../..").Path
$taskRoot = Join-Path $PSScriptRoot 'tasks'
$manifest = Get-Content -LiteralPath "$PSScriptRoot/manifest.json" -Raw | ConvertFrom-Json
$tasks = $manifest.tasks
if ($Profile -eq 'Graphify') {
    $graphifyProfile = Get-Content -LiteralPath "$PSScriptRoot/graphify-manifest.json" -Raw | ConvertFrom-Json
    $tasks = foreach ($case in $graphifyProfile.tasks) {
        $task = $manifest.tasks | Where-Object id -eq $case.id | Select-Object -First 1
        if (-not $task) { throw "Unknown Graphify fixture $($case.id)." }
        $task.map = $case.map
        $task | Add-Member -Force NoteProperty probe $case.probe
        $task | Add-Member -Force NoteProperty omitEditPaths $case.omitEditPaths
        $task | Add-Member -Force NoteProperty alternateTests $case.alternateTests
        $task
    }
} elseif ($Client -eq 'Claude' -and $Mode -eq 'Run') { throw 'Use -Profile Graphify with -Client Claude.' }
$schedule = @(Get-BenchmarkSchedule $tasks)
$Root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Root)
$rowsPath = Join-Path $Root 'runs.jsonl'
$runPath = Join-Path $Root 'run.json'
if ($Mode -eq 'Report') {
    $metadata = Get-Content -LiteralPath $runPath -Raw | ConvertFrom-Json
    $rows = if (Test-Path -LiteralPath $rowsPath) { @(Get-Content -LiteralPath $rowsPath | ConvertFrom-Json) }
    if ($metadata.profile -eq 'Graphify') { Update-GraphifyTraceEvidence $Root @($rows) $metadata.client }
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
$graphifyVersion = if ($graphify -and ($Profile -eq 'Graphify' -or $Mode -eq 'Run')) {
    $versionCheck = Invoke-BenchmarkProcess $graphify @('--version') $Project 30
    if ($versionCheck.exitCode -eq 0) { $versionCheck.stdout.Trim() }
}
if ($Profile -eq 'Graphify' -and $graphifyVersion -ne "graphify $($graphifyProfile.graphifyVersion)" -and $Mode -eq 'Verify') {
    throw "Graphify $($graphifyProfile.graphifyVersion) is required for this profile. Found '$graphifyVersion'."
}
if ($Mode -eq 'Run') {
    if ($Client -eq 'Claude' -and -not $PSBoundParameters.ContainsKey('Model')) { throw 'Pass an explicit Claude model ID using -Model.' }
    $agent = (Get-Command $Client.ToLowerInvariant() -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    $cliVersion = if ($agent) { Invoke-Checked $agent @('--version') $Project }
    $blocker = if (-not $agent) { "$Client CLI is missing." }
        else {
            $authArgs = if ($Client -eq 'Claude') { @('auth','status') } else { @('login','status') }
            $auth = Invoke-BenchmarkProcess $agent $authArgs $Project 30
            if ($Client -eq 'Claude') {
                try { $state = $auth.stdout | ConvertFrom-Json -ErrorAction Stop } catch { $state = $null }
                if ($state.loggedIn -eq $false) { 'Claude Code is signed out.' }
                elseif ($auth.exitCode -ne 0 -or $state.loggedIn -ne $true) { 'Claude Code authentication status could not be verified.' }
            } elseif ($auth.exitCode -ne 0) { 'Codex authentication status could not be verified.' }
        }
    if (-not $blocker -and $Profile -eq 'Graphify' -and $graphifyVersion -ne "graphify $($graphifyProfile.graphifyVersion)") {
        $blocker = "Graphify $($graphifyProfile.graphifyVersion) is required for this profile. Found '$graphifyVersion'."
    }
    if ($blocker) {
        $metadata = [ordered]@{
            schemaVersion=1; startedUtc=[DateTime]::UtcNow.ToString('o'); profile=$Profile; client=$Client; cli=$cliVersion
            graphify=$graphifyVersion; tasks=$tasks; schedule=$schedule; model=$Model; effort=$Effort
            timeoutSeconds=$TimeoutSeconds; stopReason="$blocker No scored sessions were started."
        }
        $metadata | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $runPath -Encoding utf8NoBOM
        Write-BenchmarkReport $Root $schedule @() $metadata
        Write-Warning $metadata.stopReason
        exit 2
    }
}

function Invoke-SelectedBenchmark([string] $Repo, [string] $Prompt, [int] $Timeout, [hashtable] $Environment) {
    if ($Client -eq 'Claude') { Invoke-ClaudeBenchmark $agent $Repo $Prompt $Model $Effort $Timeout $Environment }
    else { Invoke-CodexBenchmark $agent $Repo $Prompt $Model $Effort $Timeout $Environment $WindowsSandbox }
}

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
        Invoke-BenchmarkPatch (Join-Path $taskRoot "$($task.id)/reference.patch") $repo
        $green = @(Invoke-TaskChecks $task $repo)
        $proof = [pscustomobject]@{ task=$task.id; tree=$templates[$task.id].tree; red=$red; green=$green }
        if ($Profile -eq 'Graphify') {
            $mapRepo = Join-Path $Root "verify-map-$($task.id)"
            New-TaskCopy $templates[$task.id] $mapRepo
            $proof | Add-Member NoteProperty graphify (Set-GraphifyTaskContext $task $mapRepo 'optimized' -VerifyRefresh)
        }
        $proof | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $Root "$($task.id).json") -Encoding utf8NoBOM
        if (@($green | Where-Object exitCode -ne 0).Count) { throw "$($task.id): reference grade failed. $($green.output -join ' | ')" }
        Write-Host "PASS $($task.id): judge red at start and reference plus regressions green"
    }
    return
}
$rates = if ($RatesPath) { Get-Content -LiteralPath $RatesPath -Raw | ConvertFrom-Json }
if ($rates -and $Client -eq 'Claude') { throw 'The available rate card does not price Claude cache writes. Omit -RatesPath for Claude.' }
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
    schemaVersion = 1; startedUtc = [DateTime]::UtcNow.ToString('o'); profile=$Profile; client=$Client
    tasks=$tasks; schedule=$schedule; model=$Model; resolvedModelVersion=$null; effort=$Effort
    cli=$cliVersion; graphify=$graphifyVersion
    python=$pythonVersion; pytest=$pytestVersion; powerShell=$PSVersionTable.PSVersion.ToString()
    windowsPowerShell=Invoke-Checked $windowsPowerShell @('-NoProfile','-Command','$PSVersionTable.PSVersion.ToString()') $Project
    permissions=if ($Client -eq 'Claude') { 'acceptEdits, selected built-in tools, project settings, scoped Bash allowances, fresh sessions' }
        else { 'workspace-write, paired run-local temp writable, approval never, user config ignored' }
    windowsSandbox=if ($Client -eq 'Codex') { $WindowsSandbox }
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
[IO.File]::WriteAllText((Join-Path $probeRepo 'benchmark-smoke.ps1'), "Write-Output 'EFES_TEST_PROBE_OK'")
$probeContext = Set-TaskContext $probeTask $probeRepo 'optimized'
$probeEnv = Get-TaskEnvironment $probeTask $probeRepo
$probePrompt = @"
Do only the workspace smoke check. In the current checkout run: Set-Content -LiteralPath './write-probe.txt' -Value EFES_WRITE_PROBE_OK
Then run the existing local script: & './benchmark-smoke.ps1'
Use the existing permission settings. Report the command outcomes.
"@
if ($Client -eq 'Claude') {
    $probePrompt = "Do only the workspace smoke check. Create ./write-probe.txt with content EFES_WRITE_PROBE_OK using Write. Run pwsh -NoProfile -File ./benchmark-smoke.ps1 using Bash. Use existing permissions."
}
if ($Profile -eq 'Graphify') {
    $probePrompt += "`nFollow the repository's navigation instructions to locate $($probeTask.probe) and verify its definition in source. Put the navigation step first."
} elseif ($probeContext.mapDirect -eq 'hit') {
    $probePrompt += "`nAlso probe the ready index once: & '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query Context"
}
$probe = Invoke-SelectedBenchmark $probeRepo $probePrompt ([math]::Min(120, $TimeoutSeconds)) $probeEnv
[IO.File]::WriteAllText((Join-Path $Root 'workspace-probe.jsonl'), $probe.stdout)
[IO.File]::WriteAllText((Join-Path $Root 'workspace-probe.stderr'), $probe.stderr)
$marker = Join-Path $probeRepo 'write-probe.txt'
$writeVerified = $probe.exitCode -eq 0 -and (Test-Path -LiteralPath $marker -PathType Leaf) -and
    [IO.File]::ReadAllText($marker).Trim() -ceq 'EFES_WRITE_PROBE_OK'
$testVerified = $probe.telemetry.smokeVerified
$metadata.workspaceProbe = [pscustomobject]@{
    writeVerified=$writeVerified; testVerified=$testVerified; wallSeconds=$probe.seconds
    contextSeconds=$probeContext.seconds; mapBuildSeconds=$probeContext.mapSeconds; mapHost=$probeContext.mapDirect
    mapQuerySeconds=$probeContext.querySeconds
    usage=$probe.telemetry
}
if ($Profile -eq 'Graphify' -and -not $metadata.stopReason -and
    (-not $testVerified -or $probe.telemetry.mapOutcome -ne 'hit' -or $probe.telemetry.mapProbes -ne 1 -or
        -not $probe.telemetry.mapFirst -or $probe.telemetry.directGraphAccess -or
        $probeTask.files[0] -notin $probe.telemetry.mapPaths -or $probeTask.files[0] -notin $probe.telemetry.verifiedPaths)) {
    $metadata.stopReason = 'The live preflight could not verify the test command and a single relevant ready-map hit followed by source verification. No scored sessions were started.'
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
if ($metadata.stopReason) { Write-Warning $metadata.stopReason; exit 2 }

foreach ($entry in $schedule) {
    $task = $tasks | Where-Object id -eq $entry.task
    $tag = "$($entry.task)-$($entry.repeat)-$($entry.arm)"
    $repo = Join-Path $Root "$tag/repo"
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $repo))
    $row = [ordered]@{
        task=$entry.task; repeat=$entry.repeat; arm=$entry.arm; order=$entry.order; sourceTree=$templates[$task.id].tree
        status='infra-error'; correct=$false; usageStatus='missing'; input=$null; cached=$null; output=$null
        seconds=$null; copySeconds=$null; setupSeconds=$null; mapSetupSeconds=$null; mapQuerySeconds=$null; checkpointSeconds=$null
        projectedCost=$null; fileReadStatus='unavailable'; fileReads=@(); testCommands=@(); checks=@()
        mapExpected=$task.map; mapDirect=$null; mapOutcome='not-attempted'; mapProbes=0; graphAccess=$false; changed=@(); detail=$null
    }
    $accountBlocked = $false
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        New-TaskCopy $templates[$task.id] $repo
        $row.copySeconds = [math]::Round($timer.Elapsed.TotalSeconds, 3)
        $context = Set-TaskContext $task $repo $entry.arm
        $row.setupSeconds = $context.seconds
        $row.mapSetupSeconds = $context.mapSeconds
        $row.mapQuerySeconds = $context.querySeconds
        $row.checkpointSeconds = $context.checkpointSeconds
        $row.mapDirect = $context.mapDirect
        $environment = Get-TaskEnvironment $task $repo
        $prompt = Get-Content -LiteralPath (Join-Path $taskRoot "$($task.id)/prompt.md") -Raw
        if ($task.omitEditPaths) {
            $prompt = $prompt.Replace('Edit only `src/click/core.py` and `tests/test_defaults.py`.', 'Limit edits to the existing implementation and regression-test files that own this behavior.')
            if ($task.files | Where-Object { $prompt.Contains($_) }) { throw 'A path-free task revealed a target path.' }
        }
        $prompt += if ($Client -eq 'Claude') { "`nUse Edit or Write in this workspace. Run tests via ``python -m pytest -q`` or ``pwsh -NoProfile -File ./tests/Test-Efes.ps1`` as applicable. Keep the existing permissions." }
            else { "`nFor edits in this Windows workspace, use PowerShell file editing commands in the current repository. Keep the existing sandbox settings." }
        $row.promptSha256 = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($prompt)))
        $modelRun = Invoke-SelectedBenchmark $repo $prompt $TimeoutSeconds $environment
        [IO.File]::WriteAllText((Join-Path $Root "$tag/trace.jsonl"), $modelRun.stdout)
        [IO.File]::WriteAllText((Join-Path $Root "$tag/trace.stderr"), $modelRun.stderr)
        $row.seconds = $modelRun.seconds
        $row.processExit = $modelRun.exitCode
        foreach ($field in @('usageStatus','input','cached','output','completedTurns','malformed',
            'fileReadStatus','fileReads','testCommands','mapProbes','mapOutcome','cacheCreation','graphAccess',
            'mapFirst','mapPaths','verifiedPaths','directGraphAccess')) {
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
            $patch = Invoke-Checked $git (@('diff', '--binary', 'HEAD', '--') + $scope.files) $repo
            [IO.File]::WriteAllText((Join-Path $Root "$tag/submission.patch"), $patch + [Environment]::NewLine)
            $gradeRepo = Join-Path $Root "$tag/grade"
            $row.checks = @(Invoke-CandidateChecks $task $templates[$task.id] $repo $scope.files $gradeRepo)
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
