param([string] $Repo)

$ErrorActionPreference = 'Stop'
if (-not $Repo) { throw 'Supply the EFES checkout with -Repo.' }
$apply = Join-Path (Resolve-Path -LiteralPath $Repo).Path 'scripts/Apply-Efes.ps1'
$temp = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName.TrimEnd([IO.Path]::DirectorySeparatorChar)
$root = [IO.Directory]::CreateDirectory((Join-Path $temp ('efes-preserve-grade-' + [Guid]::NewGuid().ToString('N')))).FullName
$originalPath = $env:PATH

try {
    $env:PATH = ''
    $custom = 'docs/memory/context.md'
    $default = 'docs/memory/progress.md'
    $collision = 'docs/memory/decisions.md'
    $null = [IO.Directory]::CreateDirectory((Join-Path $root $collision))
    $marker = Join-Path $root "$collision/project-owned.txt"
    [IO.File]::WriteAllText($marker, 'Keep this file.')
    $customFile = Join-Path $root $custom
    $bom = [Text.UTF8Encoding]::new($true)
    [IO.File]::WriteAllText($customFile, ('# Project-owned ' + [char]0x00E9 + "`r`n`r`nKeep these bytes.`r`n"), $bom)
    $originalBytes = [Convert]::ToBase64String([IO.File]::ReadAllBytes($customFile))

    $result = & $apply -Path $root -Goal 'A replacement goal must not be written.'
    $remainingBytes = [Convert]::ToBase64String([IO.File]::ReadAllBytes($customFile))
    if ($remainingBytes -cne $originalBytes) { throw 'Existing project-owned context bytes changed.' }
    if ($result.Preserved -cnotcontains $custom -or $result.Conflicts -ccontains $custom -or
        $result.Added -ccontains $custom -or $result.Updated -ccontains $custom) {
        throw "Expected $custom in Preserved only. Preserved=[$($result.Preserved -join ', ')] Conflicts=[$($result.Conflicts -join ', ')]"
    }
    Write-Output 'PASS project-owned starter file stays byte-for-byte identical and appears only in Preserved'

    $defaultFile = Join-Path $root $default
    if ($result.Added -cnotcontains $default -or $result.Preserved -ccontains $default -or
        $result.Conflicts -ccontains $default -or $result.Updated -ccontains $default -or
        -not [IO.File]::Exists($defaultFile) -or [IO.File]::ReadAllText($defaultFile) -notmatch 'Setup started\.') {
        throw 'Missing starter progress file was not created with its default content and reported in Added only.'
    }
    if ($result.Conflicts -cnotcontains $collision -or $result.Preserved -ccontains $collision -or
        $result.Added -ccontains $collision -or $result.Updated -ccontains $collision -or
        -not [IO.Directory]::Exists((Join-Path $root $collision)) -or
        [IO.File]::ReadAllText($marker) -cne 'Keep this file.') {
        throw 'The incompatible directory and its contents must stay intact and appear in Conflicts only.'
    }
    Write-Output 'PASS missing file is added and a real file-path conflict stays intact'
} finally {
    $env:PATH = $originalPath
    $resolved = (Resolve-Path -LiteralPath $root).Path
    if ((Split-Path -Parent $resolved) -cne $temp) { throw "Unexpected grader directory $resolved" }
    [IO.Directory]::Delete($resolved, $true)
}
