[CmdletBinding()]
param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][string]$Backup,[switch]$Apply)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'EfesUpdate.ps1')
$root=(Resolve-Path -LiteralPath $Path).ProviderPath
$dir=(Resolve-Path -LiteralPath $Backup).ProviderPath
$record=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $dir 'recovery.json')))
if ($record.root -cne $root -or $record.schema -ne 1) { throw 'Recovery target mismatch.' }
$paths=@{}
foreach ($item in $record.items) {
    $dest=Get-EfesProjectFilePath $root $item.path
    $paths[$item.path]=$dest
    if ((Get-EfesRecoveryHash $dest) -cne $item.after) { throw "Newer edits or missing file at $($item.path)" }
    if ($item.before) {
        if ($item.file -cnotmatch '^b-[a-f0-9]{32}\.bak$' -or (Get-EfesRecoveryHash (Get-EfesProjectFilePath $dir $item.file)) -cne $item.before) { throw 'Invalid recovery data.' }
    }
}
$createdDirectories=@()
$createdProp=$record.PSObject.Properties['createdDirectories']
if ($createdProp) {
    if ($createdProp.Value -isnot [array] -or @($createdProp.Value | Where-Object { $_ -isnot [string] }).Count) {
        throw 'Invalid recovery directory entries.'
    }
    $createdDirectories=@(foreach ($rel in $createdProp.Value) {
        Get-EfesProjectFilePath $root $rel -Directory
    })
}
if ($Apply) {
    $tx=Start-EfesTransaction $root
    try {
        Backup-EfesTxFile $tx $root @($paths.Keys)
        foreach ($item in $record.items) {
            $dest=Get-EfesProjectFilePath $root $item.path
            if ((Get-EfesRecoveryHash $dest) -cne $item.after) { throw 'Destination changed during recovery.' }
            if ($item.before) {
                $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
                [IO.File]::Copy((Join-Path $dir $item.file),$dest,$true)
            }
            else { [IO.File]::Delete($dest) }
        }
        foreach ($directory in ($createdDirectories | Sort-Object Length -Descending)) {
            if ([IO.Directory]::Exists($directory) -and
                -not ([IO.File]::GetAttributes($directory) -band [IO.FileAttributes]::ReparsePoint) -and
                -not ([IO.Directory]::EnumerateFileSystemEntries($directory) | Select-Object -First 1)) {
                [IO.Directory]::Delete($directory)
            }
        }
        Complete-EfesTransaction $tx
    } catch { Restore-EfesTransaction $tx $root; throw }
}
[pscustomobject]@{Applied=[bool]$Apply; Files=$paths.Count; Root=$root}
