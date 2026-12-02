[CmdletBinding()]
param(
    [string] $Path = '.',
    [switch] $Rebuild,
    [switch] $Semantic,
    [switch] $CodeOnly,
    [switch] $PromptForKey,
    [ValidateSet('Auto', 'Env', 'Dpapi')][string] $KeySource = 'Auto',
    [string] $SecretPath,
    [ValidateRange(2000, 120000)][int] $SemanticTokenBudget = 30000,
    [ValidateRange(10, 300)][int] $SemanticTimeoutSeconds = 60,
    [ValidateRange(0, 2)][int] $MaxSemanticRetries = 1,
    [switch] $Json
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
. (Join-Path $PSScriptRoot 'GraphifyCli.ps1')

$timer = [Diagnostics.Stopwatch]::StartNew()

function Write-UpdateResult($Result, [int] $ExitCode) {
    $Result | Add-Member -Force NoteProperty ElapsedSeconds ([math]::Round($timer.Elapsed.TotalSeconds, 3))
    if ($Json) {
        Write-Output ($Result | ConvertTo-Json -Depth 6 -Compress)
    } else {
        Write-Output $Result
    }
    exit $ExitCode
}

$project = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
if (-not $project -or -not $project.PSIsContainer -or ($project.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    Write-UpdateResult ([pscustomobject]@{ Status = 'pending'; Mode = 'invalid-path'; Reason = 'Choose a real project folder.'; FallbackReason = $null; ReparsedCount = 0; SemanticStatus = 'not-requested' }) 1
}
$root = $project.FullName

$graphify = Get-EfesGraphify
$indexerVersion = Get-EfesGraphifyVersion $graphify
if (-not $graphify -or -not $indexerVersion) {
    Write-UpdateResult ([pscustomobject]@{ Status = 'pending'; Mode = 'unavailable'; Reason = 'Graphify CLI is unavailable.'; FallbackReason = $null; ReparsedCount = 0; SemanticStatus = 'not-requested' }) 1
}

# Verify Git output safety before touching graphify-out/.
$git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($git) {
    $inWorktree = & {
        $ErrorActionPreference = 'SilentlyContinue'
        (& $git.Source -C $root rev-parse --is-inside-work-tree 2>$null) -eq 'true'
    }
    if ($inWorktree) {
        $tracked = & {
            $ErrorActionPreference = 'SilentlyContinue'
            $t1 = @(& $git.Source -C $root ls-files -- graphify-out/ 2>$null)
            $t2 = @(& $git.Source -C $root ls-files --deleted -- graphify-out/ 2>$null)
            $t1 + $t2
        }
        if ($tracked.Count -gt 0) {
            Write-UpdateResult ([pscustomobject]@{ Status = 'pending'; Mode = 'blocked'; Reason = 'graphify-out contains tracked Git paths.'; FallbackReason = $null; ReparsedCount = 0; SemanticStatus = 'not-requested' }) 1
        }
        $ignored = & {
            $ErrorActionPreference = 'SilentlyContinue'
            & $git.Source -C $root check-ignore --quiet --no-index -- graphify-out/ 2>$null
            $LASTEXITCODE -eq 0
        }
        if (-not $ignored) {
            Write-UpdateResult ([pscustomobject]@{ Status = 'pending'; Mode = 'blocked'; Reason = 'graphify-out is not excluded by Git ignore rules.'; FallbackReason = $null; ReparsedCount = 0; SemanticStatus = 'not-requested' }) 1
        }
    }
}

$repair = Repair-EfesInterruptedMapSwap $root
$liveDir = Join-Path $root 'graphify-out'
$existingMap = Get-EfesMapFiles $liveDir $root
$prevState = if ($existingMap) { Read-EfesIndexState $liveDir } else { $null }
$configHash = Get-EfesIndexConfigHash $root
$ignorePatterns = Get-EfesIgnorePatterns $root
$currentFiles = Get-EfesIndexSnapshot $root $(if ($prevState) { $prevState.files } else { $null })
$diff = Compare-EfesIndexSnapshots $(if ($prevState) { $prevState.files } else { $null }) $currentFiles
$consent = Get-EfesProjectGraphifyConsent $root

$stateValid = $null -ne $existingMap -and $null -ne $prevState -and
    $prevState.schemaVersion -eq 1 -and $prevState.wrapperVersion -eq 1 -and
    $prevState.indexerVersion -ceq $indexerVersion -and $prevState.configHash -ceq $configHash

function Test-StagedGraph([string] $StagedOut, [string[]] $RemovedPaths) {
    $map = Get-EfesMapFiles $StagedOut $root
    if (-not $map) { return [pscustomobject]@{ Valid = $false; Reason = 'Staged map files are incomplete.' } }
    try {
        $graph = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($map.Graph.FullName))
    } catch {
        return [pscustomobject]@{ Valid = $false; Reason = 'Staged graph.json could not be parsed.' }
    }
    if (-not ($graph.nodes -is [array]) -or $graph.nodes.Length -eq 0 -or [string]::IsNullOrWhiteSpace([string] $graph.nodes[0].id)) {
        return [pscustomobject]@{ Valid = $false; Reason = 'Staged graph has no usable nodes.' }
    }
    $removedSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $RemovedPaths) { if ($p) { $null = $removedSet.Add($p.Replace('\', '/')) } }

    foreach ($node in $graph.nodes) {
        $sf = [string] $node.source_file
        if (-not $sf) { continue }
        $norm = $sf.Replace('\', '/')
        if ($removedSet.Contains($norm)) { return [pscustomobject]@{ Valid = $false; Reason = "Stale deleted/renamed node remained for $norm." } }
        if (Test-EfesExcludedPath $norm $ignorePatterns) { return [pscustomobject]@{ Valid = $false; Reason = "Excluded or secret path indexed in nodes: $norm." } }
    }
    if ($graph.links -is [array]) {
        foreach ($link in $graph.links) {
            $sf = [string] $link.source_file
            if (-not $sf) { continue }
            $norm = $sf.Replace('\', '/')
            if ($removedSet.Contains($norm)) { return [pscustomobject]@{ Valid = $false; Reason = "Stale deleted/renamed link remained for $norm." } }
            if (Test-EfesExcludedPath $norm $ignorePatterns) { return [pscustomobject]@{ Valid = $false; Reason = "Excluded or secret path indexed in links: $norm." } }
        }
    }
    foreach ($entry in $map.Entries) {
        $norm = $entry.Name.Replace('\', '/')
        if ($removedSet.Contains($norm)) { return [pscustomobject]@{ Valid = $false; Reason = "Stale manifest entry remained for $norm." } }
        if (Test-EfesExcludedPath $norm $ignorePatterns) { return [pscustomobject]@{ Valid = $false; Reason = "Excluded or secret path in manifest: $norm." } }
    }
    return [pscustomobject]@{ Valid = $true; Reason = $null }
}

function Invoke-AtomicMapSwap([string] $StagedOut) {
    $backupDir = Join-Path $root ('.efes-map-backup-' + [Guid]::NewGuid().ToString('N'))
    $movedLive = $false
    try {
        if (Test-Path -LiteralPath $liveDir) {
            [IO.Directory]::Move($liveDir, $backupDir)
            $movedLive = $true
        }
        [IO.Directory]::Move($StagedOut, $liveDir)
    } catch {
        if ($movedLive -and -not (Test-Path -LiteralPath $liveDir) -and (Test-Path -LiteralPath $backupDir)) {
            [IO.Directory]::Move($backupDir, $liveDir)
        }
        throw
    } finally {
        if (Test-Path -LiteralPath $backupDir) { Remove-EfesRegularDir $backupDir }
    }
}

$removedPaths = @($diff.Deleted) + @($diff.Renamed | ForEach-Object { $_.from })
$changedCount = $diff.Added.Count + $diff.Modified.Count + $diff.Deleted.Count + $diff.Renamed.Count
$mode = 'noop'
$fallbackReason = $null
$reparsedCount = 0

if ($Rebuild -or -not $stateValid -or $changedCount -gt 0) {
    $mode = 'incremental'
    if ($Rebuild) {
        $mode = 'rebuild'
        $fallbackReason = 'explicit-rebuild'
    } elseif (-not $existingMap) {
        $mode = 'rebuild'
        $fallbackReason = 'missing-map'
    } elseif (-not $prevState) {
        $mode = 'rebuild'
        $fallbackReason = 'missing-state'
    } elseif ($prevState.indexerVersion -cne $indexerVersion) {
        $mode = 'rebuild'
        $fallbackReason = 'indexer-version-changed'
    } elseif ($prevState.configHash -cne $configHash) {
        $mode = 'rebuild'
        $fallbackReason = 'config-hash-changed'
    }

    $stageName = '.efes-map-stage-' + [Guid]::NewGuid().ToString('N')
    $stageRoot = Join-Path $root $stageName
    $stagedOut = Join-Path $stageRoot 'graphify-out'
    $stagedRelOut = "$stageName/graphify-out"
    $null = [IO.Directory]::CreateDirectory($stageRoot)
    try {
        if ($mode -eq 'incremental') {
            Copy-Item -LiteralPath $liveDir -Destination $stagedOut -Recurse -Force
            Push-Location -LiteralPath $root
            try {
                $incEnv = @{ GRAPHIFY_OUT = $stagedRelOut; GRAPHIFY_FORCE = '1' }
                $run = Invoke-EfesGraphify $graphify @('update', '.', '--force') $incEnv
            } finally { Pop-Location }
            $check = if ($run.ExitCode -eq 0) { Test-StagedGraph $stagedOut $removedPaths } else { [pscustomobject]@{ Valid = $false; Reason = "graphify update exited $($run.ExitCode)." } }
            if (-not $check.Valid) {
                $mode = 'rebuild'
                $fallbackReason = "incremental-fallback: $($check.Reason)"
                Remove-EfesRegularDir $stagedOut
            }
        }

        if ($mode -eq 'rebuild') {
            Push-Location -LiteralPath $root
            try {
                $rebEnv = @{ GRAPHIFY_OUT = 'graphify-out' }
                $run = Invoke-EfesGraphify $graphify @('extract', '.', '--code-only', '--out', $stageRoot) $rebEnv
            } finally { Pop-Location }
            $check = if ($run.ExitCode -eq 0) { Test-StagedGraph $stagedOut $removedPaths } else { [pscustomobject]@{ Valid = $false; Reason = "graphify extract exited $($run.ExitCode)." } }
            if (-not $check.Valid) {
                Write-UpdateResult ([pscustomobject]@{
                    Status = 'pending'
                    Mode = 'failed'
                    Recovered = $repair.Recovered
                    IndexerVersion = $indexerVersion
                    ConfigHash = $configHash
                    Reason = $check.Reason
                    FallbackReason = $fallbackReason
                    ReparsedCount = 0
                    SemanticStatus = 'not-requested'
                }) 1
            }
        }

        $prevSemHash = if ($prevState -and $prevState.semanticHash -and $mode -eq 'incremental') { [string]$prevState.semanticHash } else { $null }
        $prevSemBack = if ($prevState -and $prevState.semanticBackend -and $mode -eq 'incremental') { [string]$prevState.semanticBackend } else { $null }
        Write-EfesIndexState $stagedOut $indexerVersion $configHash $currentFiles $prevSemHash $prevSemBack
        Invoke-AtomicMapSwap $stagedOut
    } finally {
        Remove-EfesRegularDir $stageRoot
    }
    $reparsedCount = if ($mode -eq 'rebuild') { $currentFiles.Count } else { $diff.Added.Count + $diff.Modified.Count + $diff.Renamed.Count }
}

# Optional bounded Gemini semantic enrichment (AST-first; always falls back cleanly to live local AST graph).
$semanticStatus = 'not-requested'
$semanticReason = $null
$semanticBlocked = @()
$semanticKeySource = 'none'
$semanticModel = if ($consent.Model) { $consent.Model } else { 'graphify-default' }
$runSemantic = (-not $CodeOnly) -and ($Semantic -or ($consent.SemanticConsent -and $consent.FreeTierAcknowledged))

if ($runSemantic) {
    if (-not $consent.SemanticConsent -or -not $consent.FreeTierAcknowledged) {
        $semanticStatus = 'skipped-no-consent'
        $semanticReason = 'Per-project semanticConsent and freeTierAcknowledged must both be true in docs/memory/project.json.'
    } elseif ($consent.Provider -cne 'gemini') {
        $semanticStatus = 'skipped-unsupported-provider'
        $semanticReason = "Unsupported semantic provider '$($consent.Provider)'; only explicit 'gemini' is allowed."
    } else {
        $effectiveKeySource = if ($PSBoundParameters.ContainsKey('KeySource')) {
            $KeySource
        } elseif ($consent.KeySource -eq 'dpapi-only') {
            'Dpapi'
        } elseif ($consent.KeySource -eq 'env-only') {
            'Env'
        } else {
            'Auto'
        }
        $cred = Resolve-EfesGeminiCredential $SecretPath $effectiveKeySource
        if ((-not $cred -or [string]::IsNullOrEmpty($cred.Value)) -and $PromptForKey) {
            $manageScript = Join-Path $PSScriptRoot 'Manage-GeminiSecret.ps1'
            if (Test-Path -LiteralPath $manageScript -PathType Leaf) {
                $manageParams = @{ Action = 'Set' }
                if (-not [string]::IsNullOrWhiteSpace($SecretPath)) { $manageParams['SecretPath'] = $SecretPath }
                $null = & $manageScript @manageParams
                $cred = Resolve-EfesGeminiCredential $SecretPath $effectiveKeySource
            }
        }
        $secretVal = if ($cred) { $cred.Value } else { $null }
        $semanticKeySource = if ($cred) { $cred.Source } else { 'none' }
        $cred = $null
        try {
            if ([string]::IsNullOrEmpty($secretVal)) {
                $semanticStatus = 'skipped-no-key'
                $semanticKeySource = 'none'
                $semanticReason = 'No global GEMINI_API_KEY environment variable or DPAPI key found. Set GEMINI_API_KEY globally or run Manage-GeminiSecret.ps1 -Action Set (never commit .env to git) to resume with Gemini.'
            } else {
                $screen = Test-EfesSemanticSafety $root $consent.Allowlist
                if (-not $screen.Safe) {
                    $semanticStatus = 'blocked-secret-screen'
                    $semanticBlocked = $screen.BlockedFiles
                    $semanticReason = $screen.Reason
                } else {
                    $fileDigest = ($currentFiles.Keys | Sort-Object | ForEach-Object { "$_=$($currentFiles[$_].sha256)" }) -join '|'
                    $semHash = Get-EfesTextSha256 "v1|$indexerVersion|$configHash|$semanticModel|$($consent.Allowlist -join ',')|$fileDigest"
                    $latestState = Read-EfesIndexState $liveDir
                    if (-not $Rebuild -and $latestState -and $latestState.semanticHash -ceq $semHash -and $latestState.semanticBackend -ceq 'gemini') {
                        $semanticStatus = 'cached'
                        $semanticReason = 'Semantic graph is already current for this revision.'
                    } else {
                        $semStageName = '.efes-map-stage-' + [Guid]::NewGuid().ToString('N')
                        $semStageRoot = Join-Path $root $semStageName
                        $semStagedOut = Join-Path $semStageRoot 'graphify-out'
                        $null = [IO.Directory]::CreateDirectory($semStageRoot)
                        try {
                            $semArgs = @('extract', '.', '--backend', 'gemini', '--token-budget', "$SemanticTokenBudget", '--max-concurrency', '1', '--api-timeout', "$SemanticTimeoutSeconds", '--out', $semStageRoot)
                            if ($consent.Model) { $semArgs += @('--model', $consent.Model) }
                            $attempts = 0
                            $semRun = $null
                            do {
                                $attempts++
                                Push-Location -LiteralPath $root
                                try {
                                    $semRun = Invoke-EfesGraphify $graphify $semArgs @{ GRAPHIFY_OUT = 'graphify-out' } $secretVal ($SemanticTimeoutSeconds + 15)
                                } finally { Pop-Location }
                                if ($semRun.ExitCode -eq 0) { break }
                                $combined = "$($semRun.Output)`n$($semRun.Stderr)"
                                if ($combined -match '(?i)429|RESOURCE_EXHAUSTED|quota|rate.?limit') {
                                    $semanticStatus = 'fallback-quota'
                                    $semanticReason = 'Gemini free-tier quota or rate limit reached; retained local AST graph.'
                                    break
                                }
                                if ($combined -match '(?i)401|403|API_KEY_INVALID|invalid.*api.?key|permission.?denied') {
                                    $semanticStatus = 'fallback-auth'
                                    $semanticReason = 'Gemini authentication failed (invalid or revoked key); retained local AST graph.'
                                    break
                                }
                            } while ($attempts -le $MaxSemanticRetries)

                            if ($semRun -and $semRun.ExitCode -eq 0) {
                                $semCheck = Test-StagedGraph $semStagedOut $removedPaths
                                if ($semCheck.Valid) {
                                    Write-EfesIndexState $semStagedOut $indexerVersion $configHash $currentFiles $semHash 'gemini'
                                    Invoke-AtomicMapSwap $semStagedOut
                                    $semanticStatus = 'applied'
                                } else {
                                    $semanticStatus = 'fallback-error'
                                    $semanticReason = "Semantic output rejected before commit: $($semCheck.Reason)"
                                }
                            } elseif ($semanticStatus -eq 'not-requested') {
                                $semanticStatus = 'fallback-error'
                                $semanticReason = Protect-EfesRedactedText "Gemini semantic extraction failed (exit $($semRun.ExitCode)); retained local AST graph." $secretVal
                            }
                        } finally {
                            Remove-EfesRegularDir $semStageRoot
                        }
                    }
                }
            }
        } finally {
            $secretVal = $null
        }
    }
}

Write-UpdateResult ([pscustomobject]@{
    Status = 'ready'
    Mode = $mode
    Recovered = $repair.Recovered
    IndexerVersion = $indexerVersion
    ConfigHash = $configHash
    Added = $diff.Added
    Modified = $diff.Modified
    Deleted = $diff.Deleted
    Renamed = $diff.Renamed
    UnchangedCount = $diff.Unchanged.Count
    ReparsedCount = $reparsedCount
    FallbackReason = $fallbackReason
    SemanticStatus = $semanticStatus
    SemanticKeySource = $semanticKeySource
    SemanticModel = $semanticModel
    SemanticBlockedFiles = $semanticBlocked
    SemanticReason = $semanticReason
}) 0
