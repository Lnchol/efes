[CmdletBinding()]
param(
    [string] $Path = '.',
    [ValidateSet('Codex','Claude','Antigravity')][string] $Client = 'Codex',
    [ValidateRange(1, [int]::MaxValue)][int] $EveryCommits = 5,
    [ValidateRange(1, [int]::MaxValue)][int] $BudgetTokens = 20000,
    [ValidateRange(1, 100)][int] $MaxPercent = 85,
    [switch] $Force,
    [switch] $NoSave
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $Path).ProviderPath

function Get-SkillBudgetStatePath([string] $Root) {
    $localData = [Environment]::GetFolderPath('LocalApplicationData')
    # Windows app containers redirect LocalApplicationData to a session-specific directory.
    if ($env:OS -eq 'Windows_NT' -and $localData -match '[\\/]Packages[\\/]sandbox\.\{[^}]+\}[\\/]AC$') {
        $localData = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'AppData/Local'
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $key = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Root))).Replace('-','') }
    finally { $sha.Dispose() }
    $fallback = Join-Path $localData "EFES/state/$key/skill-budget-$Client.json"
    $stateDir = Join-Path $Root 'docs/memory/checkpoints/.state'
    $stateFile = Join-Path $stateDir "skill-budget-$Client.json"
    $current = $Root
    foreach ($part in 'docs','memory','checkpoints','.state',"skill-budget-$Client.json") {
        $current = Join-Path $current $part
        $entry = Get-Item -LiteralPath $current -Force -ErrorAction SilentlyContinue
        if ($entry -and ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $fallback }
    }
    $inGit = $false
    $node = [IO.DirectoryInfo]$Root
    while ($null -ne $node) {
        $marker = Join-Path $node.FullName '.git'
        if ([IO.File]::Exists($marker) -or [IO.Directory]::Exists($marker)) { $inGit = $true; break }
        $node = $node.Parent
    }
    if (-not $inGit) { return $stateFile }
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) { return $fallback }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    try {
        & $git.Source -C $Root check-ignore -q -- "docs/memory/checkpoints/.state/skill-budget-$Client.json" 2>$null
        if ($LASTEXITCODE -eq 0) { return $stateFile }
    } finally {
        $ErrorActionPreference = $prev
        $global:LASTEXITCODE = 0
    }
    return $fallback
}

function Get-CommitCount([string] $Root) {
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) { return 0 }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    try {
        $raw = & $git.Source -C $Root rev-list --count HEAD 2>$null
        if ($LASTEXITCODE -eq 0 -and $raw -match '^\d+$') { return [int]$raw }
    } finally {
        $ErrorActionPreference = $prev
        $global:LASTEXITCODE = 0
    }
    return 0
}

$commitCount = Get-CommitCount $root
$statePath = Get-SkillBudgetStatePath $root
$lastCommitCount = $null
if ([IO.File]::Exists($statePath)) {
    try {
        $prevState = [IO.File]::ReadAllText($statePath) | ConvertFrom-Json
        if ($null -ne $prevState.lastCommitCount) { $lastCommitCount = [int]$prevState.lastCommitCount }
    } catch { $lastCommitCount = $null }
}

if (-not $Force -and $null -ne $lastCommitCount -and $commitCount -ge $lastCommitCount -and ($commitCount - $lastCommitCount) -lt $EveryCommits) {
    return
}

$seenSkills = @{}
$duplicates = [System.Collections.Generic.List[string]]::new()
$activeSkills = 0
$totalChars = 0

function Add-SkillDir([string] $Dir, [string] $SourceLabel, [switch] $SkipJunctions) {
    if (-not (Test-Path -LiteralPath $Dir -PathType Container)) { return }
    $children = @(Get-ChildItem -LiteralPath $Dir -Directory -Force -ErrorAction SilentlyContinue)
    foreach ($child in $children) {
        if ($SkipJunctions -and ($child.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        $sk = Join-Path $child.FullName 'SKILL.md'
        if (-not (Test-Path -LiteralPath $sk -PathType Leaf)) { continue }
        $name = $child.Name
        $fmLen = 0
        try {
            $txt = [IO.File]::ReadAllText($sk)
            if ($txt -match '(?ms)^---\r?\n(.*?)\r?\n---') {
                $fm = $Matches[1]
                $fmLen = $fm.Length
                if ($fm -match '(?m)^name:\s*(.+)$') { $name = $Matches[1].Trim() }
            }
        } catch { continue }
        $script:activeSkills++
        $script:totalChars += ($fmLen + $sk.Length + 20)
        if ($seenSkills.ContainsKey($name)) {
            if ($seenSkills[$name] -ne $SourceLabel) {
                $entry = "$name ($($seenSkills[$name]) + $SourceLabel)"
                if (-not $duplicates.Contains($entry)) { $duplicates.Add($entry) }
            }
        } else {
            $seenSkills[$name] = $SourceLabel
        }
    }
}

$homeDir = [Environment]::GetFolderPath('UserProfile')
$layout = if ($Client -eq 'Claude') { '.claude' } else { '.agents' }
Add-SkillDir (Join-Path $root "$layout/skills") "project:$layout" -SkipJunctions
Add-SkillDir (Join-Path $homeDir "$layout/skills") "global:$layout" -SkipJunctions
if ($Client -eq 'Codex') { Add-SkillDir (Join-Path $homeDir '.codex/skills') 'global:.codex' -SkipJunctions }

$obsoleteNames = @('netlify', 'graphify', 'efes-smart-routing')
$obsoleteEnabled = [System.Collections.Generic.List[string]]::new()
$pluginsLoaded = $false

if ($Client -eq 'Antigravity') {
Add-SkillDir (Join-Path $homeDir '.gemini/config/skills') 'global:config' -SkipJunctions
Add-SkillDir (Join-Path $homeDir '.gemini/antigravity/builtin/skills') 'builtin'
$addr = if ($env:ANTIGRAVITY_LS_ADDRESS) { $env:ANTIGRAVITY_LS_ADDRESS } else { 'localhost:5387' }
try {
    if ($addr -notmatch '^(localhost|127\.0\.0\.1|\[::1\]):\d{1,5}$') { throw 'Use a local endpoint.' }
    $headers = @{}
    if ($env:ANTIGRAVITY_CSRF_TOKEN) { $headers['x-codeium-csrf-token'] = $env:ANTIGRAVITY_CSRF_TOKEN }
    $body = @{ workspaceUris = @() } | ConvertTo-Json -Compress
    $resp = Invoke-RestMethod -Method Post `
        -Uri "http://$addr/exa.language_server_pb.LanguageServerService/GetAllPlugins" `
        -ContentType 'application/json' -Headers $headers -Body $body -TimeoutSec 2 -MaximumRedirection 0 -ErrorAction Stop
    $pluginsLoaded = $true
    foreach ($pl in @($resp.plugins)) {
        if (-not $pl -or $pl.disabled) { continue }
        $pName = [string]$pl.name
        if ($obsoleteNames -contains $pName -and -not $obsoleteEnabled.Contains($pName)) {
            $obsoleteEnabled.Add($pName)
        }
        if ($pl.path) {
            Add-SkillDir (Join-Path $pl.path 'skills') "plugin:$pName"
        }
    }
} catch { }

# 2. Fallback to agy plugin list --json when LS RPC is unavailable
if (-not $pluginsLoaded) {
    $agy = Get-Command agy -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($agy) {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = 'SilentlyContinue'
        try {
            $raw = & $agy.Source plugin list --json 2>$null
            if ($LASTEXITCODE -eq 0 -and $raw) {
                $pls = ($raw -join "`n") | ConvertFrom-Json
                $pluginsLoaded = $true
                foreach ($pl in @($pls)) {
                    if (-not $pl -or -not $pl.enabled) { continue }
                    $pName = [string]$pl.name
                    if ($obsoleteNames -contains $pName -and -not $obsoleteEnabled.Contains($pName)) {
                        $obsoleteEnabled.Add($pName)
                    }
                    if ($pl.path) {
                        Add-SkillDir (Join-Path $pl.path 'skills') "plugin:$pName"
                    }
                }
            }
        } catch { } finally {
            $ErrorActionPreference = $prev
            $global:LASTEXITCODE = 0
        }
    }
}

}
$localBloat = [System.Collections.Generic.List[string]]::new()
$manifestPath = Join-Path $root 'docs/efes/manifest.json'
if ([IO.File]::Exists($manifestPath)) {
    try {
        $mf = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
        if ($mf.components -and (!$mf.profile.installProfile -or $mf.profile.installProfile -eq 'Standard')) {
            foreach ($prop in $mf.components.PSObject.Properties) {
                if ($prop.Name -like 'skill:*' -and $prop.Name -notin @('skill:efes-code-map', 'skill:smart-routing') -and $prop.Name -notin $mf.profile.includedComponents) {
                    $localBloat.Add($prop.Name)
                }
            }
        }
    } catch { }
}

$estTokens = [int][math]::Round($totalChars / 3.8)
$capTokens = [int][math]::Floor($BudgetTokens * $MaxPercent / 100)
$budgetPct = [math]::Round(($estTokens / $BudgetTokens) * 100, 1)

$issues = [System.Collections.Generic.List[string]]::new()
if ($estTokens -gt $capTokens) { $issues.Add("OVER_BUDGET:$estTokens/$capTokens") }
if ($obsoleteEnabled.Count -gt 0) { $issues.Add("OBSOLETE_PLUGINS:" + ($obsoleteEnabled -join ',')) }
if ($duplicates.Count -gt 0) { $issues.Add("DUPLICATE_SKILLS:" + ($duplicates -join ',')) }
if ($localBloat.Count -gt 0) { $issues.Add("LOCAL_EFES_BLOAT:" + ($localBloat -join ',')) }

$status = if ($issues.Count -eq 0) { 'UNKNOWN' } else { 'ACTION_REQUIRED' }
$nextCheckAt = $commitCount + $EveryCommits

if (!$NoSave) {
try {
    $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($statePath))
    $stateObj = [ordered]@{
        schema = 1
        lastCommitCount = $commitCount
        checkedAtUtc = [DateTime]::UtcNow.ToString('o')
        estTokens = $estTokens
        budgetPct = $budgetPct
        status = $status
    }
    [IO.File]::WriteAllText($statePath, ($stateObj | ConvertTo-Json -Compress) + "`n", [Text.UTF8Encoding]::new($false))
} catch { }
}

[pscustomobject]@{
    coverage = 'partial'
    client = $Client
    pluginInventory = $pluginsLoaded
    missing = @('host tokenization','MCP','subagents','unobserved plugins')
    status = $status
    commitCount = $commitCount
    nextCheckAt = $nextCheckAt
    activeSkills = $activeSkills
    estTokens = $estTokens
    budgetPct = $budgetPct
    capTokens = $capTokens
    issues = $issues.ToArray()
} | ConvertTo-Json -Compress
