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

function Get-BenchmarkSummary($Schedule, $Rows) {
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
            $stats.passingTokenPairs++
            $stats.passingBaselineTokens += $leftTokens
            $stats.passingOptimizedTokens += $rightTokens
        }
    }
    $stats.recommend = $count -gt 0 -and $stats.optimizedPassed -eq $count -and
        $stats.tokenPairs -eq $count -and $stats.qualityRegressions -eq 0 -and
        $stats.passingTokenPairs -gt 0 -and $stats.optimizedTokens -lt $stats.baselineTokens -and
        $stats.passingOptimizedTokens -lt $stats.passingBaselineTokens
    [pscustomobject] $stats
}


function Test-RegressionTestDelta([string] $Repo, [string] $Diff) {
    $assertion = if ($Repo -eq 'efes') { 'Assert-True\b' } else { 'assert\b|(?:with\s+)?pytest\.raises\(' }
    $Diff -match "(?m)^\+\s*(?:$assertion)"
}
