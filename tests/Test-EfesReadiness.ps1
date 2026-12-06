param([string] $Project, [string] $Source, [string] $ExpectedCommit, [switch] $GraphifyUnavailable)

$readiness = Join-Path $Source 'scripts/EfesReadiness.ps1'
if (-not [IO.File]::Exists($readiness)) { throw 'The post-install readiness verifier is missing.' }
. $readiness

$installer = Join-Path $Source 'scripts/Apply-Efes.ps1'
$scenario = @{
    Status = 'PASS'
    AuthRequired = $true
    AuthPresent = $true
    ActiveRoot = $Project
    CreatedAt = [DateTimeOffset]::UtcNow.AddSeconds(5).ToUnixTimeSeconds()
    RulesLoaded = $true
    Discovery = $true
    ShadowedSkill = $null
}
function Invoke-EfesCodexProbe([string] $Root, [string] $Rules) {
    $skills = @(Get-ChildItem -LiteralPath (Join-Path $Root '.agents/skills') -Filter 'SKILL.md' -Recurse -File |
        ForEach-Object {
            $scope = if ($_.Directory.Name -ceq $scenario.ShadowedSkill) { 'user' } else { 'repo' }
            [pscustomobject]@{ name = $_.Directory.Name; path = $_.FullName; enabled = $true; scope = $scope }
        })
    [pscustomobject]@{
        EvidenceSource = 'fixture'; Status = $scenario.Status; Version = '0.173.0'
        AuthRequired = $scenario.AuthRequired; AuthPresent = $scenario.AuthPresent
        ActiveRoot = $scenario.ActiveRoot; CreatedAt = $scenario.CreatedAt; RulesLoaded = $scenario.RulesLoaded
        Discovery = $scenario.Discovery; Skills = $skills; Secret = 'fixture-private-value'
    }
}

function Invoke-ReadyFixture([string] $Pin = $ExpectedCommit) {
    Get-EfesReadinessReport -Path $Project -ExpectedCommit $Pin -Installer $installer
}

if ($GraphifyUnavailable) {
    $blockedGraph = Invoke-ReadyFixture
    $graph = $blockedGraph.Capabilities | Where-Object Id -eq 'runtime:graphify'
    Assert-True ($blockedGraph.ExitCode -eq 1 -and $graph.Requirement -eq 'required' -and $graph.Status -eq 'BLOCKED') 'An opted-in Graphify runtime with no usable executable must be a required blocker.'
    Write-Output 'PASS readiness blocks the opted-in Graphify runtime when its required executable is absent'
    return
}

$ready = Invoke-ReadyFixture
Assert-True ($ready.Status -eq 'READY' -and $ready.ExitCode -eq 0 -and $ready.EvidenceSource -eq 'fixture') 'Pinned disk identity and independent runtime evidence must both be present in a READY result.'
Assert-True (($ready.Capabilities | Where-Object Id -eq 'skill:smart-routing').Probe -match 'skills/list' -and
    ($ready.Capabilities | Where-Object Id -eq 'instructions:AGENTS.md').Probe -match 'prompt-input' -and
    ($ready.Capabilities | Where-Object Id -eq 'runtime:graphify').Status -eq 'NOT APPLICABLE') 'The report must identify the runtime evidence and retain optional exclusions.'
Assert-True (($ready | ConvertTo-Json -Depth 8) -notmatch 'fixture-private-value') 'Do not expose raw probe objects.'
$scenario.ShadowedSkill = 'frontend-design'
$optionalFailure = Invoke-ReadyFixture
Assert-True ($optionalFailure.ExitCode -eq 0 -and ($optionalFailure.Capabilities | Where-Object Id -eq 'skill:frontend-design').Status -eq 'FAILED') 'An optional discovery failure stays visible without blocking required capabilities.'
$scenario.ShadowedSkill = 'smart-routing'
$shadowed = Invoke-ReadyFixture
Assert-True ($shadowed.ExitCode -eq 1 -and ($shadowed.Capabilities | Where-Object Id -eq 'skill:smart-routing').Status -eq 'FAILED') 'A same-name user skill must not substitute for the project bundle.'
$scenario.ShadowedSkill = $null

$freshTime = $scenario.CreatedAt
$scenario.CreatedAt = [DateTimeOffset]::UtcNow.AddHours(-1).ToUnixTimeSeconds()
$restart = Invoke-ReadyFixture
Assert-True ($restart.Status -eq 'RESTART REQUIRED' -and $restart.ExitCode -eq 2) 'A chat opened before installation must require a restart even if discovery succeeds.'
$scenario.CreatedAt = $freshTime

$scenario.AuthPresent = $false
$signedOut = Invoke-ReadyFixture
Assert-True ($signedOut.Status -eq 'NOT READY' -and $signedOut.ExitCode -eq 1 -and
    ($signedOut.Capabilities | Where-Object Id -eq 'runtime:codex-auth').Status -eq 'BLOCKED') 'Missing required authentication must block READY.'
$scenario.AuthPresent = $true

$scenario.Status = 'BLOCKED'
$missing = Invoke-ReadyFixture
Assert-True ($missing.Status -eq 'NOT READY' -and ($missing.Capabilities | Where-Object Id -eq 'runtime:codex').Status -eq 'BLOCKED') 'Missing Codex must block READY with a distinct status.'
$scenario.Status = 'PASS'

$scenario.Discovery = $false
$failure = Invoke-ReadyFixture
Assert-True ($failure.ExitCode -eq 1 -and ($failure.Capabilities | Where-Object Id -eq 'skill:smart-routing').Status -eq 'FAILED') 'A failed discovery response must prevent READY.'
$scenario.Discovery = $true

$badPin = Invoke-ReadyFixture ('0' * 40)
Assert-True ($badPin.ExitCode -eq 1 -and ($badPin.Capabilities | Where-Object Id -eq 'release:efes').Status -eq 'MISMATCH') 'A mismatched installed commit must prevent READY.'
$receiptBytes = [IO.File]::ReadAllBytes((Join-Path $Project 'docs/efes/manifest.json'))
$receiptPath = Join-Path $Project 'docs/efes/manifest.json'
$receiptTime = [IO.File]::GetLastWriteTimeUtc($receiptPath)
try {
    $savedReceipt = Read-EfesHostManifest $Project
    $savedReceipt.upstream.version = '99.0.0'
    Write-EfesJsonFile $receiptPath $savedReceipt
    $versionMismatch = Invoke-ReadyFixture
    Assert-True ($versionMismatch.ExitCode -eq 1 -and ($versionMismatch.Capabilities | Where-Object Id -eq 'release:efes').Status -eq 'MISMATCH') 'A false version label on a matching commit must prevent READY.'
} finally {
    [IO.File]::WriteAllBytes($receiptPath, $receiptBytes)
    [IO.File]::SetLastWriteTimeUtc($receiptPath, $receiptTime)
}

$rulesPath = Join-Path $Project 'AGENTS.md'
$ruleBytes = [IO.File]::ReadAllBytes($rulesPath)
$ruleTime = [IO.File]::GetLastWriteTimeUtc($rulesPath)
try {
    [IO.File]::AppendAllText($rulesPath, "`nFixture-only conflict.`n")
    $conflict = Invoke-ReadyFixture
    Assert-True ($conflict.ExitCode -eq 1 -and ($conflict.Capabilities | Where-Object Id -eq 'instructions:AGENTS.md').Status -eq 'CONFLICT') 'A local rule edit must remain visible and block READY.'
} finally {
    [IO.File]::WriteAllBytes($rulesPath, $ruleBytes)
    [IO.File]::SetLastWriteTimeUtc($rulesPath, $ruleTime)
}
$jsonReport = & (Join-Path $Source 'scripts/Test-EfesReady.ps1') -Path $Project -ExpectedCommit $ExpectedCommit -Format Json
$cliExit = $LASTEXITCODE
$parsed = ConvertFrom-Json -InputObject $jsonReport
Assert-True ($cliExit -eq 1 -and $parsed.Status -eq 'NOT READY' -and $parsed.EvidenceSource -eq 'codex-native' -and
    ($parsed.Capabilities | Where-Object Id -eq 'runtime:codex').Status -eq 'BLOCKED') 'Verifier CLI must emit one valid JSON report and exit 1 when Codex is absent.'
Write-Output 'PASS readiness fixtures: READY, restart, missing Codex/auth, failed or shadowed discovery, optional failure, release mismatch, rule conflict, and redaction'
