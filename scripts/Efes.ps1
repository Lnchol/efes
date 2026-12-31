[CmdletBinding()]
param(
    [Parameter(Position=0,Mandatory)][ValidateSet('plan','check','apply','update','rollback','uninstall','doctor')][string] $Command,
    [string] $Path = '.',
    [string] $Backup,
    [string] $ExpectedPlan,
    [switch] $Apply,
    [string] $Profile,
    [string] $Goal,
    [string[]] $ExcludeComponents,
    [string[]] $IncludeComponents,
    [hashtable] $Resolution,
    [switch] $PruneExcluded,
    [ValidateSet('Codex','Claude','Antigravity')][string] $Client = 'Codex'
)
$ErrorActionPreference = 'Stop'
if ($Command -eq 'rollback') {
    if (!$Backup) { throw 'Supply -Backup from the installation result.' }
    return & (Join-Path $PSScriptRoot 'Restore-Efes.ps1') -Path $Path -Backup $Backup -Apply:$Apply
}
$options = @{ Path = $Path }
foreach ($key in 'Profile','Goal','ExpectedPlan','ExcludeComponents','IncludeComponents','Resolution','PruneExcluded') {
    if ($PSBoundParameters.ContainsKey($key)) { $options[$key] = $PSBoundParameters[$key] }
}
if ($Command -eq 'uninstall') { $options.Uninstall = $true }
$options.DryRun = $Command -in @('plan','check','doctor') -or ($Command -eq 'uninstall' -and !$ExpectedPlan)
$result = & (Join-Path $PSScriptRoot 'Apply-Efes.ps1') @options
if ($Command -ne 'doctor') { return $result }

. (Join-Path $PSScriptRoot 'EfesUpdate.ps1')
$root = (Resolve-Path -LiteralPath $Path).ProviderPath
$receipt = Read-EfesHostManifest $root
$issues = [Collections.Generic.List[string]]::new()
if (!$receipt) { $issues.Add('Missing installation receipt') }
if ($result.Status -ne 'planned') { $issues.Add("Installer status $($result.Status)") }
foreach ($detail in $result.ConflictDetails) { $issues.Add("$($detail.Kind) $($detail.Path)") }
foreach ($change in $result.FilePlan) { $issues.Add("$($change.Action) $($change.Path)") }
$layout = if ($Client -eq 'Claude') { '.claude' } else { '.agents' }
$skills = @()
foreach ($item in $result.UpdatePlan.Items) {
    if ($item.Id -notlike 'skill:*' -or $item.State -eq 'excluded') { continue }
    $name = $item.Id.Substring(6)
    try {
        $file = Get-EfesProjectFilePath $root "$layout/skills/$name/SKILL.md"
        if ([IO.File]::Exists($file)) { $skills += $name } else { $issues.Add("Missing skill $name") }
    } catch { $issues.Add("Invalid path for $name") }
}
$recommend = 'Standard'
if ([IO.File]::Exists((Join-Path $root 'main.tex'))) { $recommend = 'Research' }
elseif ([IO.File]::Exists((Join-Path $root 'package.json'))) { $recommend = 'Product' }
elseif ([IO.File]::Exists((Join-Path $root 'AGENTS.md')) -and !$receipt) { $recommend = 'Legacy' }
try {
    $rules = [IO.File]::ReadAllText((Get-EfesProjectFilePath $root 'AGENTS.md'))
    if ($rules -match 'Only use Python' -and ([IO.File]::Exists((Join-Path $root 'pyproject.toml')) -or [IO.File]::Exists((Join-Path $root 'requirements.txt')))) {
        $issues.Add('Python project conflicts with restrictive language instructions')
    }
    if ($rules -match 'Start-Session.ps1' -and 'smart-routing' -notin $skills) { $issues.Add('Startup references unavailable routing') }
} catch { $issues.Add('Cannot read project instructions') }
$estimate = $null
try {
    $estimate = & (Join-Path $PSScriptRoot '../skills/smart-routing/Check-SkillBudget.ps1') -Path $root -Client $Client -Force -NoSave | ConvertFrom-Json
    foreach ($issue in $estimate.issues) { $issues.Add($issue) }
} catch { $issues.Add('Metadata estimate unavailable') }
[pscustomobject]@{
    Status = if ($issues.Count) { 'DEGRADED' } else { 'UNVERIFIED' }
    Client = $Client
    Profile = $result.Profile
    SuggestedProfile = $recommend
    InstalledSkills = $skills
    Issues = $issues.ToArray()
    Session = 'UNKNOWN'
    Discovery = 'UNKNOWN'
    Budget = 'UNKNOWN'
    MetadataEstimate = $estimate
    Next = 'Verify discovery and startup in a fresh client. Use Test-EfesReady.ps1 for pinned Windows Codex.'
}
