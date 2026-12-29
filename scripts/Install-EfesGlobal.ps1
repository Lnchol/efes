[CmdletBinding()]
param(
    [string] $StarterPath = (Split-Path -Parent $PSScriptRoot),
    [ValidateSet('Agents', 'Claude')][string[]] $Targets = @('Agents', 'Claude'),
    [string] $HomeOverride,
    [string] $ConfigRootOverride,
    [switch] $DryRun,
    [switch] $Uninstall
)

$ErrorActionPreference = 'Stop'
$skillName = 'efes-install'
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Assert-NotReparsePoint([string] $PathToCheck) {
    if ([IO.File]::Exists($PathToCheck) -or [IO.Directory]::Exists($PathToCheck)) {
        $attrs = [IO.File]::GetAttributes($PathToCheck)
        if (($attrs -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Refusing to use reparse point path: $PathToCheck"
        }
    }
}

function Assert-TargetChainSafe([string] $BaseDir, [string[]] $Segments) {
    $current = $BaseDir
    foreach ($segment in $Segments) {
        $current = Join-Path $current $segment
        Assert-NotReparsePoint $current
    }
}

function Assert-DirectoryTreeSafe([string] $DirPath) {
    Assert-NotReparsePoint $DirPath
    if (-not [IO.Directory]::Exists($DirPath)) { return }
    foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($DirPath)) {
        Assert-NotReparsePoint $entry
        if ([IO.Directory]::Exists($entry)) {
            Assert-DirectoryTreeSafe $entry
        }
    }
}

function Test-BytesEqual([byte[]] $Left, [byte[]] $Right) {
    if ($null -eq $Left -or $null -eq $Right) { return $false }
    if ($Left.Length -ne $Right.Length) { return $false }
    for ($i = 0; $i -lt $Left.Length; $i++) {
        if ($Left[$i] -ne $Right[$i]) { return $false }
    }
    return $true
}

function Write-BytesAtomic([string] $DestPath, [byte[]] $Bytes) {
    $parent = [IO.Path]::GetDirectoryName($DestPath)
    if (-not [IO.Directory]::Exists($parent)) {
        $null = [IO.Directory]::CreateDirectory($parent)
    }
    Assert-NotReparsePoint $parent
    Assert-NotReparsePoint $DestPath
    $tempPath = Join-Path $parent ('.efes-tmp-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllBytes($tempPath, $Bytes)
        if ([IO.File]::Exists($DestPath)) {
            [IO.File]::Replace($tempPath, $DestPath, [NullString]::Value)
        } else {
            [IO.File]::Move($tempPath, $DestPath)
        }
    } finally {
        if ([IO.File]::Exists($tempPath)) {
            [IO.File]::Delete($tempPath)
        }
    }
}

function Get-RelativeSkillFiles([string] $RootDir) {
    $normalizedRoot = $RootDir.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    $files = [System.Collections.Generic.List[object]]::new()
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($RootDir)
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        Assert-NotReparsePoint $dir
        foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($dir)) {
            Assert-NotReparsePoint $entry
            if ([IO.Directory]::Exists($entry)) {
                $stack.Push($entry)
            } elseif ([IO.File]::Exists($entry)) {
                $rel = $entry.Substring($normalizedRoot.Length).Replace('\', '/')
                $files.Add([pscustomobject]@{
                    RelativePath = $rel
                    FullPath = $entry
                })
            }
        }
    }
    return @($files | Sort-Object RelativePath)
}

function Remove-EmptyDirectories([string] $DirPath) {
    if (-not [IO.Directory]::Exists($DirPath)) { return }
    foreach ($sub in [IO.Directory]::EnumerateDirectories($DirPath)) {
        Assert-NotReparsePoint $sub
        Remove-EmptyDirectories $sub
    }
    $hasEntries = $false
    foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($DirPath)) {
        $hasEntries = $true
        break
    }
    if (-not $hasEntries) {
        [IO.Directory]::Delete($DirPath)
    }
}

$homeDir = if (-not [string]::IsNullOrWhiteSpace($HomeOverride)) {
    [IO.Path]::GetFullPath($HomeOverride)
} else {
    [Environment]::GetFolderPath('UserProfile')
}
if ([string]::IsNullOrWhiteSpace($homeDir)) {
    throw 'Could not determine user home directory. Pass -HomeOverride.'
}

$configRoot = if (-not [string]::IsNullOrWhiteSpace($ConfigRootOverride)) {
    [IO.Path]::GetFullPath($ConfigRootOverride)
} else {
    $resolvedLocalAppData = [Environment]::GetFolderPath('LocalApplicationData')
    if ($env:OS -eq 'Windows_NT' -and $resolvedLocalAppData -match '[\\/]Packages[\\/]sandbox\.\{[^}]+\}[\\/]AC$') {
        $resolvedLocalAppData = Join-Path $homeDir 'AppData/Local'
    }
    $resolvedLocalAppData
}
if ([string]::IsNullOrWhiteSpace($configRoot)) {
    throw 'Could not determine local application data directory. Pass -ConfigRootOverride.'
}

$uniqueTargets = [System.Collections.Generic.List[string]]::new()
$seenTargets = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($t in $Targets) {
    if ($seenTargets.Add($t)) {
        $uniqueTargets.Add($t)
    }
}

$targetSpecs = [System.Collections.Generic.List[object]]::new()
foreach ($t in $uniqueTargets) {
    if ($t -ieq 'Agents') {
        $targetSpecs.Add([pscustomobject]@{
            Name = 'Agents'
            Segments = @('.agents', 'skills', $skillName)
            Path = [IO.Path]::GetFullPath((Join-Path (Join-Path (Join-Path $homeDir '.agents') 'skills') $skillName))
        })
    } elseif ($t -ieq 'Claude') {
        $targetSpecs.Add([pscustomobject]@{
            Name = 'Claude'
            Segments = @('.claude', 'skills', $skillName)
            Path = [IO.Path]::GetFullPath((Join-Path (Join-Path (Join-Path $homeDir '.claude') 'skills') $skillName))
        })
    } else {
        throw "Unsupported target: $t"
    }
}

$configDir = [IO.Path]::GetFullPath((Join-Path $configRoot 'EFES'))
$configPath = [IO.Path]::GetFullPath((Join-Path $configDir 'config.json'))

foreach ($spec in $targetSpecs) {
    Assert-TargetChainSafe $homeDir $spec.Segments
    Assert-DirectoryTreeSafe $spec.Path
}
Assert-TargetChainSafe $configRoot @('EFES', 'config.json')

$resolvedStarter = if (-not [string]::IsNullOrWhiteSpace($StarterPath)) {
    [IO.Path]::GetFullPath($StarterPath)
} else {
    ''
}

if ($Uninstall) {
    $changed = $false
    $removedTargetPaths = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($spec in $targetSpecs) {
        if ([IO.Directory]::Exists($spec.Path)) {
            $changed = $true
            $null = $removedTargetPaths.Add($spec.Path)
            if (-not $DryRun) {
                Remove-Item -LiteralPath $spec.Path -Recurse -Force
            }
        }
    }
    $allGlobalTargetPaths = @(
        [IO.Path]::GetFullPath((Join-Path (Join-Path (Join-Path $homeDir '.agents') 'skills') $skillName))
        [IO.Path]::GetFullPath((Join-Path (Join-Path (Join-Path $homeDir '.claude') 'skills') $skillName))
    )
    $anyTargetRemains = $false
    foreach ($candidatePath in $allGlobalTargetPaths) {
        if ($DryRun -and $removedTargetPaths.Contains($candidatePath)) { continue }
        if ([IO.Directory]::Exists($candidatePath)) {
            $anyTargetRemains = $true
            break
        }
    }
    if (-not $anyTargetRemains -and [IO.File]::Exists($configPath)) {
        $changed = $true
        if (-not $DryRun) {
            [IO.File]::Delete($configPath)
            if ([IO.Directory]::Exists($configDir)) {
                $remaining = $false
                foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($configDir)) {
                    $remaining = $true
                    break
                }
                if (-not $remaining) {
                    [IO.Directory]::Delete($configDir)
                }
            }
        }
    }

    $status = if ($DryRun) { 'planned' } else { 'ok' }
    $action = if ($changed) { 'uninstall' } else { 'unchanged' }
    return [pscustomobject]@{
        Status = $status
        StarterPath = $resolvedStarter
        InstalledTargets = @()
        ConfigPath = $configPath
        Action = $action
    }
}

if ([string]::IsNullOrWhiteSpace($resolvedStarter) -or -not [IO.Directory]::Exists($resolvedStarter)) {
    throw "StarterPath does not exist: $StarterPath"
}
Assert-NotReparsePoint $resolvedStarter

$sourceSkillDir = [IO.Path]::GetFullPath((Join-Path (Join-Path $resolvedStarter 'skills') $skillName))
$sourceSkillFile = Join-Path $sourceSkillDir 'SKILL.md'
if (-not [IO.Directory]::Exists($sourceSkillDir) -or -not [IO.File]::Exists($sourceSkillFile)) {
    throw "Global skill source not found: $sourceSkillFile"
}
Assert-NotReparsePoint $sourceSkillDir
Assert-NotReparsePoint $sourceSkillFile

$sourceFiles = Get-RelativeSkillFiles $sourceSkillDir
if ($sourceFiles.Count -eq 0) {
    throw "No files found in global skill source: $sourceSkillDir"
}

$sourceBytesByRel = @{}
$sourceRelSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($f in $sourceFiles) {
    $sourceBytesByRel[$f.RelativePath] = [IO.File]::ReadAllBytes($f.FullPath)
    $null = $sourceRelSet.Add($f.RelativePath)
}

$configObject = [ordered]@{
    schemaVersion = 1
    starterPath = $resolvedStarter
}
$configJson = (($configObject | ConvertTo-Json -Depth 2) -replace "`r`n", "`n") + "`n"
$configBytes = $utf8NoBom.GetBytes($configJson)

$changed = $false
$installedTargets = [System.Collections.Generic.List[string]]::new()

foreach ($spec in $targetSpecs) {
    $installedTargets.Add($spec.Path)
    $targetChanged = $false
    foreach ($f in $sourceFiles) {
        $destFile = [IO.Path]::GetFullPath((Join-Path $spec.Path ($f.RelativePath -replace '/', [IO.Path]::DirectorySeparatorChar)))
        $desired = $sourceBytesByRel[$f.RelativePath]
        $needsWrite = $true
        if ([IO.File]::Exists($destFile)) {
            $existing = [IO.File]::ReadAllBytes($destFile)
            if (Test-BytesEqual $existing $desired) {
                $needsWrite = $false
            }
        }
        if ($needsWrite) {
            $targetChanged = $true
            if (-not $DryRun) {
                Write-BytesAtomic $destFile $desired
            }
        }
    }

    if ([IO.Directory]::Exists($spec.Path)) {
        $existingFiles = Get-RelativeSkillFiles $spec.Path
        foreach ($ef in $existingFiles) {
            if (-not $sourceRelSet.Contains($ef.RelativePath)) {
                $targetChanged = $true
                if (-not $DryRun) {
                    [IO.File]::Delete($ef.FullPath)
                }
            }
        }
        if ($targetChanged -and -not $DryRun) {
            Remove-EmptyDirectories $spec.Path
        }
    } elseif (-not $DryRun) {
        $null = [IO.Directory]::CreateDirectory($spec.Path)
    }

    if ($targetChanged) { $changed = $true }
}

$configNeedsWrite = $true
if ([IO.File]::Exists($configPath)) {
    $existingConfig = [IO.File]::ReadAllBytes($configPath)
    if (Test-BytesEqual $existingConfig $configBytes) {
        $configNeedsWrite = $false
    }
}
if ($configNeedsWrite) {
    $changed = $true
    if (-not $DryRun) {
        Write-BytesAtomic $configPath $configBytes
    }
}

$status = if ($DryRun) { 'planned' } else { 'ok' }
$action = if ($changed) { 'install' } else { 'unchanged' }
return [pscustomobject]@{
    Status = $status
    StarterPath = $resolvedStarter
    InstalledTargets = $installedTargets.ToArray()
    ConfigPath = $configPath
    Action = $action
}
