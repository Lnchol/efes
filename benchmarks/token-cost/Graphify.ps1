function Set-GraphifyTaskContext($Task, [string] $Repo, [string] $Arm, [switch] $VerifyRefresh) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $paths = @('AGENTS.md', 'CLAUDE.md')
    $wrapper = '.agents/skills/efes-code-map/Query-CodeMap.ps1'
    Add-Content -LiteralPath (Join-Path $Repo '.git/info/exclude') -Value @('/.agents/', '/.claude/', '/graphify-out/')
    $rules = @(
        '# Benchmark project instructions'
        'Use targeted source search and bounded source reads. Verify behavior in source and run the relevant repository checks.'
        $(if ($Task.repo -eq 'efes') { 'The EFES repository map is docs/architecture/repo-map.md. The starter suite is tests/Test-Efes.ps1.' }
            else { 'Click source is under src/click and pytest checks are under tests.' })
    )
    if ($Arm -eq 'optimized') {
        $rules += "Before opening source, run exactly one bounded index probe in its own shell command using ``pwsh -NoProfile -File $wrapper -Query '<symbol>'``. Verify useful references in source. On a miss, stale map, absence, or denial, use targeted source search for the rest of the session."
    }
    [IO.File]::WriteAllLines((Join-Path $Repo 'AGENTS.md'), $rules)
    [IO.File]::WriteAllText((Join-Path $Repo 'CLAUDE.md'), "@AGENTS.md`n")
    $null = Invoke-Checked $git @('add', '--', 'AGENTS.md', 'CLAUDE.md') $Repo
    $context = [ordered]@{ paths=@{}; seconds=$null; mapSeconds=$null; querySeconds=$null; refreshSeconds=$null; mapDirect='not-configured' }
    if ($Arm -eq 'optimized') {
        $helper = Join-Path $Repo (Split-Path -Parent $wrapper)
        $null = [IO.Directory]::CreateDirectory($helper)
        foreach ($file in @('Query-CodeMap.ps1', 'GraphifyCli.ps1')) {
            $paths += ".agents/skills/efes-code-map/$file"
            Copy-Item -LiteralPath (Join-Path $Project "skills/efes-code-map/$file") -Destination $helper
        }
        $localOnly = @{ GRAPHIFY_OUT='graphify-out'; GRAPHIFY_NO_AUTO_REFRESH='1'; GRAPHIFY_QUERY_LOG_DISABLE='1' }
        $graphPath = Join-Path $Repo 'graphify-out/graph.json'
        if ($Task.map -ne 'absent') {
            $null = Invoke-Checked $git @('check-ignore', '--quiet', '--', 'graphify-out/') $Repo
            $build = Invoke-BenchmarkProcess $graphify @('extract', '.', '--code-only') $Repo 120 $localOnly
            $context.mapSeconds = $build.seconds
            [IO.File]::WriteAllText("$Repo-map-build.txt", $build.stdout + $build.stderr)
            if ($build.exitCode -ne 0 -or -not (Test-Path -LiteralPath $graphPath)) {
                throw "Graphify build failed for $($Task.id). See the local map-build log."
            }
            if ($Task.map -eq 'stale') {
                [IO.File]::SetLastWriteTimeUtc((Join-Path $Repo $Task.files[0]), [IO.File]::GetLastWriteTimeUtc($graphPath).AddSeconds(2))
            }
        }
        $queryArgs = @('-NoProfile', '-File', $wrapper, '-Query')
        $query = Invoke-BenchmarkProcess $pwsh ($queryArgs + $Task.probe) $Repo 60 $localOnly
        $context.querySeconds = $query.seconds
        $context.mapDirect = Get-BenchmarkMapOutcome $query.stdout $query.exitCode $false
        $expected = switch ($Task.map) { 'ready' { 'hit' } 'stale' { 'stale' } 'absent' { 'unavailable' } }
        if ($context.mapDirect -ne $expected -or ($expected -eq 'hit' -and $query.stdout -notmatch "(?m)^$([regex]::Escape($Task.files[0])):\d+\s")) {
            throw "Graphify host probe for $($Task.id) expected $expected with relevant source coverage where applicable, got $($context.mapDirect). $($query.stdout.Trim())"
        }
        if ($VerifyRefresh -and $Task.map -eq 'ready') {
            $miss = Invoke-BenchmarkProcess $pwsh ($queryArgs + 'efesmapfixture_nonexistent_2e29b7a3') $Repo 60 $localOnly
            if ((Get-BenchmarkMapOutcome $miss.stdout $miss.exitCode $false) -ne 'miss') { throw 'The ready fixture did not produce the expected miss.' }
            Add-Content -LiteralPath (Join-Path $Repo $Task.files[0]) -Value "`n# Benchmark refresh verification"
            $refresh = Invoke-BenchmarkProcess $graphify @('update', '.') $Repo 120 $localOnly
            $context.refreshSeconds = $refresh.seconds
            $refreshed = Invoke-BenchmarkProcess $pwsh ($queryArgs + $Task.probe) $Repo 60 $localOnly
            if ($refresh.exitCode -ne 0 -or (Get-BenchmarkMapOutcome $refreshed.stdout $refreshed.exitCode $false) -ne 'hit') {
                throw "Graphify refresh failed to restore a useful map for $($Task.id)."
            }
        }
    }
    foreach ($path in $paths) { $context.paths[$path] = (Get-FileHash -LiteralPath (Join-Path $Repo $path)).Hash }
    $context.seconds = [math]::Round($timer.Elapsed.TotalSeconds, 3)
    [pscustomobject]$context
}

function Get-GraphifyDecision($Schedule, $Rows, $Tasks) {
    $ready = @($Tasks | Where-Object map -eq 'ready').id
    $readySchedule = @($Schedule | Where-Object task -in $ready)
    $readyRows = @($Rows | Where-Object task -in $ready)
    $readyStats = Get-BenchmarkSummary $readySchedule $readyRows
    $overall = Get-BenchmarkSummary $Schedule $Rows
    $targets = @{}
    foreach ($task in $Tasks) { $targets[$task.id] = $task.files[0] }
    $hits = @($readyRows | Where-Object {
        $target = $targets[$_.task]
        $_.arm -eq 'optimized' -and $_.mapOutcome -eq 'hit' -and $_.mapProbes -eq 1 -and
            $_.mapFirst -and -not $_.directGraphAccess -and $target -in $_.mapPaths -and $target -in $_.verifiedPaths
    }).Count
    $contaminated = @($Rows | Where-Object { $_.arm -eq 'baseline' -and ($_.graphAccess -or $_.mapProbes -gt 0) }).Count
    $fallbackExpected = @{ stale='stale'; absent='unavailable' }
    $fallbacks = @($Rows | Where-Object {
        $_.arm -eq 'optimized' -and $_.mapExpected -in @('stale','absent') -and $_.mapProbes -eq 1 -and
            $_.mapOutcome -eq $fallbackExpected[$_.mapExpected] -and $_.mapFirst -and -not $_.directGraphAccess -and
            $targets[$_.task] -in $_.verifiedPaths
    }).Count
    $matched = @($Rows | Group-Object task,repeat | Where-Object {
        $_.Count -eq 2 -and $_.Group[0].sourceTree -and $_.Group[0].promptSha256 -and
            $_.Group[0].sourceTree -ceq $_.Group[1].sourceTree -and $_.Group[0].promptSha256 -ceq $_.Group[1].promptSha256
    }).Count
    [pscustomobject]@{
        ready=$readyStats; readyHits=$hits; contaminated=$contaminated; expectedFallbacks=$fallbacks; matchedInputs=$matched
        recommend=$overall.recommend -and $readyStats.recommend -and $hits -eq $readyStats.scheduledPerArm -and
            $fallbacks -eq ($overall.scheduledPerArm - $readyStats.scheduledPerArm) -and $contaminated -eq 0 -and
            $matched -eq $overall.scheduledPerArm
    }
}

function Update-GraphifyTraceEvidence([string] $Root, $Rows, [string] $Client) {
    foreach ($row in $Rows) {
        $attempt = Join-Path $Root "$($row.task)-$($row.repeat)-$($row.arm)"
        $trace = Join-Path $attempt 'trace.jsonl'
        if (-not (Test-Path -LiteralPath $trace -PathType Leaf)) { continue }
        $lines = Get-Content -LiteralPath $trace
        $telemetry = if ($Client -eq 'Claude') { Read-ClaudeTrace $lines (Join-Path $attempt 'repo') } else { Read-CodexTrace $lines }
        foreach ($field in @('mapOutcome','mapProbes','mapFirst','mapPaths','verifiedPaths','graphAccess','directGraphAccess')) {
            $row | Add-Member -Force NoteProperty $field $telemetry.$field
        }
    }
}
