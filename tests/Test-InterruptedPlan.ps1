$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../scripts/EfesUpdate.ps1')
$root = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ('plan-recovery-' + [guid]::NewGuid().ToString('N')))).FullName
try {
    $tx = Start-EfesTransaction $root
    $tx | Add-Member NoteProperty ExpectedAfter (@{'rules.md'=(Get-EfesLfHash 'planned');'new.md'=(Get-EfesLfHash 'created')}) -Force
    [IO.File]::WriteAllText("$root/rules.md",'original')
    Backup-EfesTxFile $tx $root @('rules.md','new.md')
    [IO.File]::WriteAllText("$root/rules.md",'planned')
    [IO.File]::WriteAllText("$root/new.md",'concurrent edit')
    $blocked = $false
    try { $null = Repair-EfesInterruptedUpdate $root } catch { $blocked = $_ -match 'newer edit' }
    if (!$blocked -or !(Test-Path $tx.JournalPath) -or [IO.File]::ReadAllText("$root/new.md") -cne 'concurrent edit' -or
        [IO.File]::ReadAllText("$root/rules.md") -cne 'planned') { throw 'Concurrent edits must block rollback before any writes.' }
    [IO.File]::WriteAllText("$root/new.md",'created')
    $result = Repair-EfesInterruptedUpdate $root
    if (!$result.Recovered -or (Test-Path "$root/new.md") -or [IO.File]::ReadAllText("$root/rules.md") -cne 'original') { throw 'Rollback failed.' }
    'PASS interrupted plan protects newer edits'
} finally {
    if ((Split-Path $root -Leaf) -match '^plan-recovery-[0-9a-f]{32}$') { Remove-Item -LiteralPath $root -Recurse -Force }
}
