[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string] $Query,
    [string] $Path = '.',
    [ValidateRange(80, 400)][int] $Budget = 200
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'GraphifyCli.ps1')

$project = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
if (-not $project -or -not $project.PSIsContainer -or ($project.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    Write-Output 'Map unavailable. Use targeted source search.'
    exit 1
}

try { $map = Get-EfesMapFiles (Join-Path $project.FullName 'graphify-out') $project.FullName } catch { $map = $null }
if (-not $map) {
    Write-Output 'Map unavailable. Use targeted source search.'
    exit 1
}
$graph = $map.Graph
$graphify = Get-EfesGraphify
if (-not $graphify) {
    Write-Output 'Graphify unavailable. Use targeted source search.'
    exit 1
}

function Get-LocalSource([string] $Relative) {
    if ([IO.Path]::IsPathRooted($Relative)) { return }
    try {
        $fullPath = [IO.Path]::GetFullPath((Join-Path $project.FullName $Relative))
        if (-not $fullPath.StartsWith($rootPrefix, $pathComparison) -or -not [IO.File]::Exists($fullPath)) { return }
        for ($item = $fullPath; -not $item.Equals($project.FullName, $pathComparison); $item = [IO.Path]::GetDirectoryName($item)) {
            if ([IO.File]::GetAttributes($item) -band [IO.FileAttributes]::ReparsePoint) { return }
        }
        return $fullPath
    } catch { return }
}

function Test-CurrentMap {
    $indexed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $extensions = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $map.Entries) {
        $sourceFile = Get-LocalSource $entry.Name
        if (-not $sourceFile -or [IO.File]::GetLastWriteTimeUtc($sourceFile) -gt $graph.LastWriteTimeUtc) { return $false }
        $null = $indexed.Add($entry.Name)
        $null = $extensions.Add([IO.Path]::GetExtension($entry.Name))
    }
    if ($indexed.Count -eq 0) { return $false }

    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($git) {
        $ErrorActionPreference = 'SilentlyContinue'
        $PSNativeCommandUseErrorActionPreference = $false
        $files = & $git.Source -C $project.FullName -c core.quotepath=false ls-files --cached --others --exclude-standard -- . 2>$null
        foreach ($file in $files) {
            if ($file -match '^(?:\.agents|\.claude|graphify-out)/' -or $indexed.Contains($file) -or
                -not $extensions.Contains([IO.Path]::GetExtension($file))) { continue }
            $sourceFile = Get-LocalSource $file
            if ($sourceFile -and [IO.File]::GetLastWriteTimeUtc($sourceFile) -gt $graph.LastWriteTimeUtc) { return $false }
        }
    }
    return $true
}

$rootPrefix = $project.FullName.TrimEnd([char[]] @('\', '/')) + [IO.Path]::DirectorySeparatorChar
$pathComparison = if ([IO.Path]::DirectorySeparatorChar -eq '\') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
try { $current = Test-CurrentMap } catch { $current = $false }
if (-not $current) {
    Write-Output 'Map is stale or its freshness is unknown. Use targeted source search.'
    exit 1
}

Push-Location -LiteralPath $project.FullName
try {
    $answer = Invoke-EfesGraphify $graphify @('query', $Query, '--graph', $graph.FullName, '--budget', "$Budget")
} finally { Pop-Location }

$references = foreach ($line in ($answer.Output -split '\r?\n')) {
    if ($line -match '^NODE (.+?) \[src=(.+?) loc=L?(\d+)(?:-L?\d+)? community=') {
        if (Get-LocalSource $Matches[2]) { '{0}:{1} {2}' -f $Matches[2], $Matches[3], $Matches[1] }
    }
}
if ($answer.ExitCode -ne 0 -or -not $references) {
    Write-Output 'No useful graph match. Use targeted source search.'
    exit 1
}

# Emit complete references so a long line cannot produce an unusable citation.
$remaining = 3 * $Budget
$written = $false
foreach ($reference in $references) {
    if ($reference.Length -gt $remaining) { continue }
    Write-Output $reference
    $written = $true
    $remaining -= $reference.Length + [Environment]::NewLine.Length
}
if (-not $written) {
    Write-Output 'No useful graph match. Use targeted source search.'
    exit 1
}
