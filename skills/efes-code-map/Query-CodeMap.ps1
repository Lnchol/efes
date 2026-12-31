[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Query,
    [string] $Path = '.',
    [ValidateRange(80,400)][int] $Budget=200,
    [switch] $ReadOnly, [switch] $Impact, [switch] $Text,
    [ValidateSet('advise','recall','remember','forget')][string] $Operation
)
if ($Operation -and ($Impact -or $Text -or ($ReadOnly -and $Operation -in @('remember','forget')))) {
    throw 'Incompatible operation and flags.'
}
$root = (Resolve-Path -LiteralPath $Path).ProviderPath
$localData = [Environment]::GetFolderPath('LocalApplicationData')
# Windows app containers redirect LocalApplicationData to a session-specific directory.
if ($env:OS -eq 'Windows_NT' -and $localData -match '[\\/]Packages[\\/]sandbox\.\{[^}]+\}[\\/]AC$') {
    $localData = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'AppData/Local'
}
function Get-EfesMapHome([string]$Root,[string]$FallbackBase) {
    if ($env:EFESMAP_HOME) { return $env:EFESMAP_HOME }
    $localCache = Join-Path $Root '.efesmap'
    if ([IO.File]::Exists($localCache)) { return Join-Path $FallbackBase '.efesmap' }
    if ([IO.Directory]::Exists($localCache) -and ([IO.File]::GetAttributes($localCache) -band [IO.FileAttributes]::ReparsePoint)) {
        return Join-Path $FallbackBase '.efesmap'
    }
    $inGit = $false
    $node = [IO.DirectoryInfo]$Root
    while ($null -ne $node) {
        $marker = Join-Path $node.FullName '.git'
        if ([IO.File]::Exists($marker) -or [IO.Directory]::Exists($marker)) { $inGit = $true; break }
        $node = $node.Parent
    }
    if (-not $inGit) { return $localCache }
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) { return Join-Path $FallbackBase '.efesmap' }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    try {
        & $git.Source -C $Root check-ignore -q -- '.efesmap/probe' 2>$null
        if ($LASTEXITCODE -eq 0) { return $localCache }
    } finally {
        $ErrorActionPreference = $prev
        $global:LASTEXITCODE = 0
    }
    Join-Path $FallbackBase '.efesmap'
}
$exe = Join-Path $localData 'EFES/bin/efesmap'
if ($env:OS -eq 'Windows_NT') { $exe += '.exe' }
$mode = if ($Impact) { 'impact' } elseif ($Text) { 'text' } else { 'query' }
$remaining = 4 * $Budget
$oldHome = $env:EFESMAP_HOME
$env:EFESMAP_HOME = Get-EfesMapHome $root $localData
Push-Location -LiteralPath $root -ErrorAction Stop
try {
    if ($Operation) {
        if (![IO.File]::Exists($exe)) { throw 'Install the current trusted efesmap binary first.' }
        $OutputEncoding = [Text.UTF8Encoding]::new($false)
        $payload = $Query | & $exe $Operation -
        $code = $LASTEXITCODE
        $global:LASTEXITCODE = 0
        if ($code -ne 0) { throw 'Evidence operation failed. Check the binary version, index and input.' }
        return ($payload -join "`n") | ConvertFrom-Json
    }
    if ([IO.File]::Exists($exe)) {
        $raw = $null
        $code = 1
        $prev = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'SilentlyContinue'
            $raw = & $exe $mode $Query 2>$null
            $code = $LASTEXITCODE
        } catch {
            $code = 1
        } finally {
            $ErrorActionPreference = $prev
            $global:LASTEXITCODE = 0
        }
        if ($code -eq 0 -and $raw) {
            $data = $null
            try { $data = ($raw -join "`n") | ConvertFrom-Json } catch { $data = $null }
            if ($data) {
                if ($data.stale) { 'Stale map. Run Update-CodeMap.ps1 and verify in source.' }
                $limited = $data.truncated
                foreach ($hit in $data.results) {
                    $line = '{0}:{1} [{2}] {3} via {4}' -f $hit.path,$hit.line,$hit.kind,$hit.owner,$hit.via
                    if ($line.Length -gt $remaining) { $limited = $true; continue }
                    $line
                    $remaining -= $line.Length
                }
                if ($limited) { 'Partial results. Narrow the query or check source.' }
                if ($remaining -lt 4 * $Budget) { return }
            }
        }
    }
    'No usable match. Use targeted source search.'
} finally { $env:EFESMAP_HOME = $oldHome; Pop-Location }
