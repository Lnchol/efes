function Invoke-BenchmarkProcess(
    [string] $File, [string[]] $Argv, [string] $Directory, [int] $TimeoutSeconds,
    [hashtable] $Environment = @{}, [string] $InputText = ''
) {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $File
    $info.WorkingDirectory = $Directory
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.RedirectStandardInput = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    $info.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    foreach ($arg in $Argv) { $info.ArgumentList.Add($arg) }
    foreach ($key in $Environment.Keys) {
        if ($null -eq $Environment[$key]) { $null = $info.Environment.Remove($key) }
        else { $info.Environment[$key] = $Environment[$key] }
    }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    $clock = [Diagnostics.Stopwatch]::StartNew()
    try {
        $null = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        try {
            if ($InputText) { $process.StandardInput.Write($InputText) }
            $process.StandardInput.Close()
        } catch [IO.IOException] {
            # An early exit is reported by the child process and its streams.
        }
        $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
        if ($timedOut -and -not $process.HasExited) { $process.Kill($true) }
        $null = [Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), 5000)
        [pscustomobject]@{
            stdout = if ($stdout.IsCompletedSuccessfully) { $stdout.Result } else { '' }
            stderr = if ($stderr.IsCompletedSuccessfully) { $stderr.Result } else { '' }
            streamsComplete = $stdout.IsCompletedSuccessfully -and $stderr.IsCompletedSuccessfully
            seconds = [math]::Round($clock.Elapsed.TotalSeconds, 3)
            timedOut = $timedOut
            exitCode = if (-not $timedOut) { $process.ExitCode }
        }
    } finally { $process.Dispose() }
}

function Assert-BenchmarkPair([string] $Expected, [string] $Actual) {
    if (-not $Expected -or $Expected -cne $Actual) { throw "Starting source mismatch ($Expected vs $Actual)." }
}

function Get-BenchmarkMapCallCount([string] $Command) {
    [regex]::Matches($Command, '(?i)(?:^|[;&|]\s*|-File\s+)["'']?(?:[^\s"'';&|]*[\\/])?Query-CodeMap\.ps1["'']?(?=\s|$|[;&|])').Count
}

function Get-BenchmarkMapPaths([string] $Output) {
    foreach ($line in ($Output.Trim() -split '\r?\n')) {
        if ($line -match '^([^:\r\n]+\.[a-z0-9]+):\d+\s+\S') { $Matches[1].Replace('\', '/') -replace '^\./' }
    }
}

function Get-BenchmarkMapOutcome([string] $Output, $ExitCode, [bool] $Denied) {
    if ($Denied -or $Output -match 'blocked by policy|not permitted|permission denied|tool use was denied|rejected by') { return 'denied' }
    switch -Regex ($Output) {
        '(?m)^Map is stale' { return 'stale' }
        '(?m)^(Map unavailable|efesmap unavailable)' { return 'unavailable' }
        '(?m)^No useful graph match' { return 'miss' }
    }
    if ($ExitCode -eq 0 -and $Output.Trim() -and
        @(Get-BenchmarkMapPaths $Output).Count -eq ($Output.Trim() -split '\r?\n').Count) { return 'hit' }
    'unknown'
}

function Test-BenchmarkDirectGraphAccess([string] $Command, [string] $ReadPath) {
    $Command -match '(?i)\befesmap(?:\.exe)?\s+(?:query|impact|text|index|daily|rebuild)\b' -or
        $Command -match '(?i)\b(Get-Content|cat|sed|type|rg|Select-String)\b[^;&\r\n]*?\.efesmap[\\/]' -or
        $ReadPath -match '(?i)(?:^|[\\/])\.efesmap(?:[\\/]|$)'
}

function Get-BenchmarkPathMentions([string] $Command) {
    foreach ($match in [regex]::Matches($Command, '(?<![\w:])(?:\./)?(?:[\w.-]+[/\\])*[\w.-]+\.(?:ps1|py|md|toml|json|ya?ml|rst)\b')) {
        $path = $match.Value.Replace('\', '/') -replace '^\./', ''
        if ($path -notmatch '^\.\./') { $path }
    }
}

function Get-BenchmarkCommandReads([string] $Command) {
    if ($Command -match '(?i)\b(Get-Content|cat|sed|type)\b') { Get-BenchmarkPathMentions $Command }
}

function Get-BenchmarkNavigationEvidence($Events) {
    $maps = [Collections.Generic.List[string]]::new()
    $mapPaths = [Collections.Generic.List[string]]::new()
    $verifiedPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $directGraphAccess = $false
    $sourceDiscovered = $false
    $mapFirst = $false
    foreach ($event in $Events) {
        $command = $event.command
        $directGraphAccess = $directGraphAccess -or (Test-BenchmarkDirectGraphAccess $command $event.readPath)
        $calls = Get-BenchmarkMapCallCount $command
        if ($calls) {
            if (-not $maps.Count) { $mapFirst = -not $sourceDiscovered }
            $outcome = Get-BenchmarkMapOutcome $event.output $event.exitCode $event.denied
            for ($i = 0; $i -lt $calls; $i++) { $maps.Add($outcome) }
            if ($outcome -eq 'hit') { $mapPaths.AddRange([string[]]@(Get-BenchmarkMapPaths $event.output)) }
            continue
        }
        if ($event.exitCode -ne 0) { continue }
        $search = $event.search -or ($command -match '(?i)\b(?:rg|grep|Select-String)\b' -and $command -notmatch '\brg\s+--files\b')
        $paths = @($event.readPath) + @(Get-BenchmarkCommandReads $command)
        if ($search) { $paths += @(Get-BenchmarkPathMentions $command) }
        $sourcePaths = @($paths | Where-Object { $_ -match '\.(ps1|py)$' -and $_ -notmatch '(?i)(?:Query-CodeMap|Update-CodeMap|benchmark-smoke)\.ps1$' })
        $sourceDiscovered = $sourceDiscovered -or $search -or $sourcePaths.Count -gt 0
        if ($maps.Count) {
            foreach ($path in $sourcePaths) { $null = $verifiedPaths.Add($path) }
        }
    }
    [pscustomobject]@{
        graphAccess = $directGraphAccess -or $maps.Count -gt 0
        directGraphAccess=$directGraphAccess; mapFirst=$mapFirst; mapProbes=$maps.Count
        mapPaths=@($mapPaths | Sort-Object -Unique); verifiedPaths=@($verifiedPaths | Sort-Object)
        mapOutcome=if ($maps.Count) { $maps -join ',' } else { 'not-attempted' }
    }
}

function Test-BenchmarkTestCommand([string] $Command) {
    $Command -match '(?i)\bpytest\b|(?:^|[\s;&]|-File\s+)[.\/\\]*tests[/\\]Test-Efes\.ps1\b|\bdotnet\s+test\b' -and
        $Command -notmatch '\b(Get-Content|Select-String|rg|cat)\b'
}

function Get-BenchmarkSchedule($Tasks) {
    for ($i = 0; $i -lt $Tasks.Count; $i++) {
        for ($rep = 1; $rep -le 2; $rep++) {
            $arms = @('baseline', 'optimized')
            if (($i + $rep) % 2 -eq 0) { [array]::Reverse($arms) }
            for ($order = 0; $order -lt $arms.Count; $order++) {
                [pscustomobject]@{ task = $Tasks[$i].id; repeat = $rep; arm = $arms[$order]; order = $order + 1 }
            }
        }
    }
}

function Get-PairedMedian($Values) {
    if (!$Values.Count) { return $null }
    $sorted = @($Values | Sort-Object)
    $mid = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return $sorted[$mid] }
    ($sorted[$mid - 1] + $sorted[$mid]) / 2
}

function Get-BenchmarkSummary($Schedule, $Rows) {
    $tokensSaved = @()
    $timeSaved = @()
    $count = @($Schedule | Where-Object arm -eq 'baseline').Count
    $stats = [ordered]@{
        scheduledPerArm = $count; baselinePassed = 0; optimizedPassed = 0
        tokenPairs = 0; passingTokenPairs = 0; cachePairs = 0; wallPairs = 0
        baselineTokens = $null; optimizedTokens = $null
        passingBaselineTokens = $null; passingOptimizedTokens = $null
        baselineUncachedOutput = $null; optimizedUncachedOutput = $null
        baselineSeconds = $null; optimizedSeconds = $null; qualityRegressions = 0
        baselineProjectedCost = $null; optimizedProjectedCost = $null; costPairs = 0
        recommend = $false
    }
    $byKey = @{}
    foreach ($row in $Rows) {
        $key = "$($row.task)/$($row.repeat)/$($row.arm)"
        if ($byKey.ContainsKey($key)) { throw "Duplicate result $key." }
        $byKey[$key] = $row
    }
    foreach ($pair in $Schedule | Where-Object arm -eq 'baseline') {
        $key = "$($pair.task)/$($pair.repeat)"
        $left = $byKey["$key/baseline"]
        $right = $byKey["$key/optimized"]
        if ($left.correct -eq $true) { $stats.baselinePassed++ }
        if ($right.correct -eq $true) { $stats.optimizedPassed++ }
        if ($left.correct -eq $true -and $null -ne $right -and $right.correct -eq $false) { $stats.qualityRegressions++ }
        if ($null -ne $left.seconds -and $null -ne $right.seconds) {
            $stats.wallPairs++
            $stats.baselineSeconds += $left.seconds
            $stats.optimizedSeconds += $right.seconds
        }
        if ($null -ne $left.projectedCost -and $null -ne $right.projectedCost) {
            $stats.costPairs++
            $stats.baselineProjectedCost += $left.projectedCost
            $stats.optimizedProjectedCost += $right.projectedCost
        }
        if ($left.usageStatus -notin @('complete', 'cache-missing') -or
            $right.usageStatus -notin @('complete', 'cache-missing')) { continue }
        $stats.tokenPairs++
        $leftTokens = $left.input + $left.output
        $rightTokens = $right.input + $right.output
        $stats.baselineTokens += $leftTokens
        $stats.optimizedTokens += $rightTokens
        if ($null -ne $left.cached -and $null -ne $right.cached) {
            $stats.cachePairs++
            $stats.baselineUncachedOutput += $leftTokens - $left.cached
            $stats.optimizedUncachedOutput += $rightTokens - $right.cached
        }
        if ($left.correct -eq $true -and $right.correct -eq $true) {
            if ($leftTokens -gt 0 -and $rightTokens -gt 0) {
                $tokensSaved += 100 * ($leftTokens - $rightTokens) / $leftTokens
            }
            if ($left.seconds -gt 0 -and $right.seconds -gt 0) {
                $timeSaved += 100 * ($left.seconds - $right.seconds) / $left.seconds
            }
            $stats.passingTokenPairs++
            $stats.passingBaselineTokens += $leftTokens
            $stats.passingOptimizedTokens += $rightTokens
        }
    }
    $stats.recommend = $count -gt 0 -and $stats.optimizedPassed -eq $count -and
        $stats.tokenPairs -eq $count -and $stats.qualityRegressions -eq 0 -and
        $stats.passingTokenPairs -gt 0 -and $stats.optimizedTokens -lt $stats.baselineTokens -and
        $stats.passingOptimizedTokens -lt $stats.passingBaselineTokens
    $stats.medianTokenSavings = Get-PairedMedian $tokensSaved
    $stats.medianTimeSavings = Get-PairedMedian $timeSaved
    $stats.targetsMet = $stats.recommend -and $tokensSaved.Count -eq $count -and $timeSaved.Count -eq $count -and
        $stats.medianTokenSavings -ge 20 -and $stats.medianTimeSavings -ge 15
    [pscustomobject] $stats
}


function Test-RegressionTestDelta([string] $Repo, [string] $Diff) {
    $assertion = if ($Repo -eq 'efes') { 'Assert-True\b' } else { 'assert\b|(?:with\s+)?pytest\.raises\(' }
    $Diff -match "(?m)^\+\s*(?:$assertion)"
}
