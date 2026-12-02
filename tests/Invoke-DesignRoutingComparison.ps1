#Requires -Version 7.3
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $BaselineRoot,
    [Parameter(Mandatory)][string] $Output,
    [ValidatePattern('^[\w.-]+$')][string] $Model = 'gpt-5.6-sol',
    [ValidateSet('low', 'medium', 'high', 'xhigh')][string] $Effort = 'low',
    [ValidateSet('unelevated', 'elevated', 'mxc')][string] $WindowsSandbox = 'unelevated',
    [ValidateRange(1, 1800)][int] $TimeoutSeconds = 600,
    [ValidateSet('all', 'design', 'review')][string] $Task = 'all',
    [ValidateSet('both', 'baseline', 'new')][string] $Arm = 'both'
)

$ErrorActionPreference = 'Stop'
$baselineRevision = '08c5cc7166299900537746c7b756803757a6e59a'
$project = (Resolve-Path "$PSScriptRoot/..").Path
$fixtures = Join-Path $PSScriptRoot 'fixtures/design-routing-eval'
$baseline = (Resolve-Path -LiteralPath $BaselineRoot).Path
if ((git -C $baseline rev-parse HEAD) -cne $baselineRevision) { throw "Use the baseline checkout at $baselineRevision." }
git -C $baseline diff --quiet HEAD -- scripts skills templates
if ($LASTEXITCODE -ne 0) { throw 'Baseline installer inputs must be clean.' }

$outputRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
if (Test-Path -LiteralPath $outputRoot) { throw 'Use a new artifact directory.' }
$null = [IO.Directory]::CreateDirectory($outputRoot)
$codex = (Get-Command codex -CommandType Application | Select-Object -First 1).Source
$node = (Get-Command node -CommandType Application | Select-Object -First 1).Source
$cli = & $codex --version
$nodeVersion = & $node --version

function Run-Process($File, $Arguments, $Cwd, $Limit, [string] $Prompt = '', [string] $TempDir = '') {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $File
    $info.WorkingDirectory = $Cwd
    $info.UseShellExecute = $false
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    if ($TempDir) { $info.Environment['TEMP'] = $TempDir; $info.Environment['TMP'] = $TempDir }
    foreach ($arg in $Arguments) { $info.ArgumentList.Add($arg) }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    $timer = [Diagnostics.Stopwatch]::StartNew()
    try {
        $null = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        try {
            if ($Prompt) { $process.StandardInput.Write($Prompt) }
            $process.StandardInput.Close()
        } catch [IO.IOException] {
            # Early exit is reflected in the process result.
        }
        $expired = -not $process.WaitForExit($Limit * 1000)
        if ($expired -and -not $process.HasExited) { $process.Kill($true) }
        $null = [Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), 5000)
        [pscustomobject]@{
            exitCode = if (-not $expired) { $process.ExitCode }
            timedOut = $expired
            seconds = [math]::Round($timer.Elapsed.TotalSeconds, 3)
            stdout = if ($stdout.IsCompletedSuccessfully) { $stdout.Result } else { '' }
            stderr = if ($stderr.IsCompletedSuccessfully) { $stderr.Result } else { '' }
        }
    } finally { $process.Dispose() }
}

function Get-FixtureFiles([string] $Cwd) {
    $files = @{}
    foreach ($file in Get-ChildItem -LiteralPath $Cwd -Recurse -File -Force) {
        $relative = [IO.Path]::GetRelativePath($Cwd, $file.FullName).Replace('\', '/')
        if ($relative -notlike '.git/*') { $files[$relative] = (Get-FileHash -LiteralPath $file.FullName).Hash }
    }
    $files
}

$schedule = @(
    @{ task = 'design'; arm = 'baseline' },
    @{ task = 'design'; arm = 'new' },
    @{ task = 'review'; arm = 'new' },
    @{ task = 'review'; arm = 'baseline' }
)
$schedule = @($schedule | Where-Object { ($Task -eq 'all' -or $_.task -eq $Task) -and ($Arm -eq 'both' -or $_.arm -eq $Arm) })
$common ='The fixture brief is approved. Complete the task inline with the project-local workflow where applicable. Use the existing workspace-write sandbox and PowerShell file editing commands for permitted source edits. Use no external services or agents. Save agent evidence in the sibling agent-evidence directory, which is writable. Use the actual browser verifier when available. End by listing the project-local skills and supporting guidance you actually consulted and which browser checks you ran.'
[pscustomobject]@{
    baselineRevision=$baselineRevision; model=$Model; effort=$Effort; cli=$cli; node=$nodeVersion
    windowsSandbox=$WindowsSandbox; timeoutSeconds=$TimeoutSeconds; schedule=$schedule
    startHash=(Get-FileHash -LiteralPath (Join-Path $fixtures 'index.html')).Hash
    fixtureFiles=(Get-FixtureFiles $fixtures)
} | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $outputRoot 'run.json') -Encoding utf8NoBOM

foreach ($slot in $schedule) {
    $tag = "$($slot.task)-$($slot.arm)"
    $runDir = Join-Path $outputRoot $tag
    $repo = Join-Path $runDir 'repo'
    $temp = Join-Path $runDir 'temp'
    $agentEvidence = Join-Path $runDir 'agent-evidence'
    foreach ($path in @($repo, $temp, $agentEvidence)) { $null = [IO.Directory]::CreateDirectory($path) }
    $row = [ordered]@{task=$slot.task; arm=$slot.arm; status='infra-error'; correct=$false }
    try {
        $setup = [Diagnostics.Stopwatch]::StartNew()
        Copy-Item -Path (Join-Path $fixtures '*') -Destination $repo -Recurse
        $starter = if ($slot.arm -eq 'baseline') { $baseline } else { $project }
        $savedPath = $env:PATH
        try {
            $env:PATH = ''
            $install = & (Join-Path $starter 'scripts/Apply-Efes.ps1') -Path $repo -Goal 'Maintain the Fieldwork queue.'
        } finally { $env:PATH = $savedPath }
        if ($install.Conflicts.Count) { throw "Fixture install has conflicts: $($install.Conflicts -join ', ')" }
        git -C $repo init --quiet
        if ($LASTEXITCODE -ne 0) { throw 'Unable to initialize the disposable fixture.' }
        $before = Get-FixtureFiles $repo
        $row.setupSeconds = [math]::Round($setup.Elapsed.TotalSeconds, 3)
        $prompt = $common + [Environment]::NewLine + [IO.File]::ReadAllText((Join-Path $fixtures "$($slot.task)-task.md"))
        [IO.File]::WriteAllText((Join-Path $runDir 'prompt.md'), $prompt)
        $result = Run-Process $codex @('-a', 'never', 'exec', '--ignore-user-config', '--ephemeral', '--sandbox', 'workspace-write',
            '--add-dir', $temp, '--add-dir', $agentEvidence, '--json', '--color', 'never', '-m', $Model,
            '-c', "model_reasoning_effort=$Effort", '-c', "windows.sandbox=$WindowsSandbox", '-') $repo $TimeoutSeconds $prompt $temp
        [IO.File]::WriteAllText((Join-Path $runDir 'trace.jsonl'), $result.stdout)
        [IO.File]::WriteAllText((Join-Path $runDir 'trace.stderr'), $result.stderr)
        $row.status = if ($result.timedOut) { 'timeout' } elseif ($result.exitCode -ne 0) { 'model-error' } else { 'complete' }
        $row.modelExit = $result.exitCode
        $row.seconds = $result.seconds
        $events = @($result.stdout -split '\r?\n' | Where-Object { $_ -match '^\{' } | ConvertFrom-Json)
        $usage = @($events | Where-Object type -eq 'turn.completed' | ForEach-Object usage)
        $row.completedTurns = $usage.Count
        foreach ($field in @('input_tokens','cached_input_tokens','output_tokens')) {
            $row[$field] = if ($usage.Count -and -not @($usage | Where-Object { $null -eq $_.$field }).Count) {
                ($usage | Measure-Object -Property $field -Sum).Sum
            }
        }
        $commands = @($events | Where-Object { $_.type -eq 'item.completed' -and $_.item.type -eq 'command_execution' } | ForEach-Object item)
        $row.observedSkillReads = @(
            foreach ($command in $commands | Where-Object { $_.exit_code -eq 0 -and $_.command -match '(?i)\b(Get-Content|cat|sed)\b' }) {
                foreach ($match in [regex]::Matches($command.command, '(?i)\.((?:agents)|(?:claude))[/\\]+skills[/\\]+([\w-]+)[/\\]+SKILL\.md')) { $match.Groups[2].Value }
            }
        ) | Sort-Object -Unique
        $row.browserCommands = @($commands | Where-Object { $_.command -match '\bnode\b.*verify\.mjs' } | Select-Object command, exit_code, status)
        $row.observedWorkerEvents = @(
            $events | Where-Object { $_.item.type -match 'collab' -or ($_.item.type -eq 'mcp_tool_call' -and $_.item.name -match 'spawn_agent') }
        ).Count
        $answer = $events | Where-Object { $_.type -eq 'item.completed' -and $_.item.type -eq 'agent_message' } | Select-Object -Last 1
        [IO.File]::WriteAllText((Join-Path $runDir 'handoff.md'), [string] $answer.item.text)
        $row.agentPngs = @(
            Get-ChildItem -LiteralPath $agentEvidence -File -Filter '*.png' |
            ForEach-Object Name
        )
        $after = Get-FixtureFiles $repo
        $row.changed = @(@($before.Keys) + @($after.Keys) | Sort-Object -Unique | Where-Object { $before[$_] -cne $after[$_] })
        $scopeOk = if ($slot.task -eq 'design') { ($row.changed -join ',') -ceq 'index.html' } else { $row.changed.Count -eq 0 }
        $row.scopeOk = $scopeOk

        $grade = Join-Path $runDir 'grade'
        $null = [IO.Directory]::CreateDirectory($grade)
        Copy-Item -Path (Join-Path $fixtures '*') -Destination $grade -Recurse
        Copy-Item -LiteralPath (Join-Path $repo 'index.html') -Destination $grade -Force
        $gradeArtifacts = Join-Path $runDir 'browser'
        $check = Run-Process $node @('verify.mjs', '--mode', $slot.task, '--artifacts', $gradeArtifacts) $grade 90
        [IO.File]::WriteAllText((Join-Path $runDir 'browser.log'), $check.stdout + $check.stderr)
        $row.browserExit = $check.exitCode
        $row.browserSeconds = $check.seconds
        $row.correct = $scopeOk -and $row.status -eq 'complete' -and $null -ne $answer -and $check.exitCode -eq 0
    } catch { $row.detail = $_.Exception.Message }
    [pscustomobject] $row | ConvertTo-Json -Depth 8 -Compress | Add-Content -LiteralPath (Join-Path $outputRoot 'runs.jsonl') -Encoding utf8NoBOM
    Write-Host "$tag $($row.status), browser=$($row.browserExit), scope=$($row.scopeOk), detail=$($row.detail)"
}
Write-Host "Comparison artifacts: $outputRoot"
