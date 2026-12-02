function Read-CodexTrace([string[]] $Lines) {
    $malformed = 0
    $completed = 0
    $inputSum = 0L
    $cacheSum = 0L
    $outputSum = 0L
    $hasInput = $true
    $hasOutput = $true
    $hasCache = $true
    $reads = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $tests = [Collections.Generic.List[object]]::new()
    $tools = [Collections.Generic.List[object]]::new()
    $smokeVerified = $false
    foreach ($line in $Lines) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try { $event = ConvertFrom-Json -InputObject $line -ErrorAction Stop }
        catch { $malformed++; continue }
        if ($event.type -eq 'turn.completed') {
            $completed++
            $u = $event.usage
            $hasInput = $hasInput -and $u.input_tokens -is [ValueType] -and $u.input_tokens -ge 0
            $hasOutput = $hasOutput -and $u.output_tokens -is [ValueType] -and $u.output_tokens -ge 0
            $hasCache = $hasCache -and $u.cached_input_tokens -is [ValueType] -and
                $u.cached_input_tokens -ge 0 -and $u.cached_input_tokens -le $u.input_tokens
            if ($hasInput) { $inputSum += $u.input_tokens }
            if ($hasOutput) { $outputSum += $u.output_tokens }
            if ($hasCache) { $cacheSum += $u.cached_input_tokens }
        }
        if ($event.type -ne 'item.completed' -or $event.item.type -ne 'command_execution') { continue }
        $item = $event.item
        $tools.Add([pscustomobject]@{ command=$item.command; output=$item.aggregated_output; exitCode=$item.exit_code; denied=($item.status -eq 'declined') })
        if ($item.exit_code -eq 0) {
            foreach ($path in (Get-BenchmarkCommandReads $item.command)) { $null = $reads.Add($path) }
            if ($item.command -match 'benchmark-smoke\.ps1' -and $item.aggregated_output -match '(?m)^EFES_TEST_PROBE_OK\s*$') { $smokeVerified = $true }
        }
        if (Test-BenchmarkTestCommand $item.command) {
            $tests.Add([pscustomobject]@{ command = $item.command; exitCode = $item.exit_code; status = $item.status })
        }
    }
    $navigation = Get-BenchmarkNavigationEvidence $tools
    $telemetry = [pscustomobject]@{
        usageStatus = if (-not $completed) { 'missing' }
            elseif ($malformed -or -not ($hasInput -and $hasOutput)) { 'partial' }
            elseif (-not $hasCache) { 'cache-missing' } else { 'complete' }
        input = if ($completed -and $hasInput) { $inputSum }
        cached = if ($completed -and $hasCache) { $cacheSum }
        output = if ($completed -and $hasOutput) { $outputSum }
        completedTurns = $completed
        malformed = $malformed
        fileReadStatus = if ($reads.Count) { 'partial' } else { 'unavailable' }
        fileReads = @($reads | Sort-Object)
        testCommands = $tests.ToArray()
        smokeVerified = $smokeVerified
    }
    foreach ($property in $navigation.PSObject.Properties) { $telemetry | Add-Member NoteProperty $property.Name $property.Value }
    $telemetry
}

function Invoke-CodexBenchmark(
    [string] $Executable, [string] $Repo, [string] $Prompt, [string] $Model,
    [string] $Effort, [int] $TimeoutSeconds, [hashtable] $Environment, [string] $WindowsSandbox
) {
    $args = @('-a', 'never', 'exec', '--ignore-user-config', '--ephemeral', '--sandbox', 'workspace-write',
        '--add-dir', $Environment.TEMP, '--json', '--color', 'never', '-m', $Model,
        '-c', "model_reasoning_effort=$Effort", '-c', "windows.sandbox=$WindowsSandbox", '-')
    $result = Invoke-BenchmarkProcess $Executable $args $Repo $TimeoutSeconds $Environment $Prompt
    $result | Add-Member -NotePropertyName telemetry -NotePropertyValue (Read-CodexTrace ($result.stdout -split '\r?\n'))
    $result
}
