function Read-ClaudeTrace([string[]] $Lines, [string] $Repo) {
    $pending = @{}
    $reads = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $tests = [Collections.Generic.List[object]]::new()
    $tools = [Collections.Generic.List[object]]::new()
    $result = $null
    $malformed = 0
    $smokeVerified = $false
    foreach ($line in $Lines) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try { $event = ConvertFrom-Json -InputObject $line -ErrorAction Stop }
        catch { $malformed++; continue }
        if ($event.type -eq 'result') {
            if ($result) { $malformed++ }
            $result = $event
        }
        foreach ($block in $event.message.content) {
            if ($event.type -eq 'assistant' -and $block.type -eq 'tool_use') {
                $pending[$block.id] = $block
            }
            if ($event.type -ne 'user' -or $block.type -ne 'tool_result') { continue }
            $call = $pending[$block.tool_use_id]
            if (-not $call) { continue }
            $pending.Remove($block.tool_use_id)
            $output = if ($block.content -is [string]) { $block.content }
                else { ($block.content | ForEach-Object text) -join "`n" }
            $command = $call.input.command
            $exitCode = if (-not $block.is_error) { 0 }
            $readPath = $null
            $toolPath = if ($call.name -eq 'Read') { $call.input.file_path } elseif ($call.name -in @('Grep','Glob')) { $call.input.path }
            if ($toolPath) {
                try { $path = [IO.Path]::GetRelativePath($Repo, [IO.Path]::GetFullPath($toolPath, $Repo)) }
                catch { $path = $null }
                if ($path -and $path -notmatch '^\.\.(?:[\\/]|$)' -and -not [IO.Path]::IsPathRooted($path)) {
                    $readPath = $path.Replace('\', '/')
                }
            }
            if ($exitCode -eq 0) {
                if ($call.name -eq 'Read' -and $readPath) { $null = $reads.Add($readPath) }
                foreach ($path in (Get-BenchmarkCommandReads $command)) { $null = $reads.Add($path) }
                if ($command -match 'benchmark-smoke\.ps1' -and $output -match '(?m)^EFES_TEST_PROBE_OK\s*$') { $smokeVerified = $true }
            }
            $tools.Add([pscustomobject]@{ command=$command; output=$output; exitCode=$exitCode; denied=$false; readPath=$readPath; search=($call.name -eq 'Grep') })
            if (Test-BenchmarkTestCommand $command) {
                $tests.Add([pscustomobject]@{ command=$command; exitCode=$exitCode; status=if ($block.is_error) { 'error' } else { 'completed' } })
            }
        }
    }
    foreach ($call in $pending.Values) {
        $tools.Add([pscustomobject]@{ command=$call.input.command; readPath=$call.input.file_path; denied=$false })
    }
    $usage = $result.usage
    $complete = $true
    foreach ($field in @('input_tokens','output_tokens','cache_read_input_tokens','cache_creation_input_tokens')) {
        $complete = $complete -and $usage.$field -is [ValueType] -and $usage.$field -ge 0
    }
    $navigation = Get-BenchmarkNavigationEvidence $tools
    $telemetry = [pscustomobject]@{
        usageStatus = if (-not $result) { 'missing' } elseif ($malformed -or -not $complete) { 'partial' } else { 'complete' }
        input = if ($complete) { [long]$usage.input_tokens + $usage.cache_read_input_tokens + $usage.cache_creation_input_tokens }
        cached = $usage.cache_read_input_tokens
        cacheCreation = $usage.cache_creation_input_tokens
        output = $usage.output_tokens
        completedTurns = [int]($result.subtype -eq 'success' -and -not $result.is_error)
        malformed = $malformed
        fileReadStatus = if ($reads.Count) { 'partial' } else { 'unavailable' }
        fileReads = @($reads | Sort-Object)
        testCommands = $tests.ToArray()
        smokeVerified = $smokeVerified
    }
    foreach ($property in $navigation.PSObject.Properties) { $telemetry | Add-Member NoteProperty $property.Name $property.Value }
    $telemetry
}

function Invoke-ClaudeBenchmark(
    [string] $Executable, [string] $Repo, [string] $Prompt, [string] $Model,
    [string] $Effort, [int] $TimeoutSeconds, [hashtable] $Environment
) {
    $allow = 'Bash(pwsh -NoProfile -File .agents/skills/efes-code-map/Query-CodeMap.ps1 -Query *),Bash(pwsh -NoProfile -File ./benchmark-smoke.ps1),Bash(pwsh -NoProfile -File ./tests/Test-Efes.ps1),Bash(powershell -NoProfile -File ./tests/Test-Efes.ps1),Bash(python -m pytest *)'
    $args = @('-p', '--verbose', '--output-format', 'stream-json', '--no-session-persistence',
        '--model', $Model, '--effort', $Effort, '--permission-mode', 'acceptEdits',
        '--setting-sources', 'project', '--strict-mcp-config', '--mcp-config', '{"mcpServers":{}}',
        '--tools', 'Read,Glob,Grep,Edit,Write,Bash', '--allowedTools', $allow)
    $envOverrides = $Environment.Clone()
    $envOverrides.CLAUDE_CODE_DISABLE_AUTO_MEMORY = '1'
    $result = Invoke-BenchmarkProcess $Executable $args $Repo $TimeoutSeconds $envOverrides $Prompt
    $result | Add-Member -NotePropertyName telemetry -NotePropertyValue (Read-ClaudeTrace ($result.stdout -split '\r?\n') $Repo)
    $result
}
