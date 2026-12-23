$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('efes-continuity-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory $root
$src=Split-Path $PSScriptRoot
$checkpoint=Join-Path $src 'skills/smart-routing/Checkpoint.ps1'
$startSession=Join-Path $src 'skills/smart-routing/Start-Session.ps1'
$updateMap=Join-Path $src 'skills/efes-code-map/Update-CodeMap.ps1'
$queryMap=Join-Path $src 'skills/efes-code-map/Query-CodeMap.ps1'
$exeName=if ($env:OS -eq 'Windows_NT') {'EFES/bin/efesmap.exe'} else {'EFES/bin/efesmap'}
$exe=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) $exeName
try {
    $file=Join-Path $root 'AGENTS.md'
    [IO.File]::WriteAllText($file,'Existing notes')
    $applied=& "$src/scripts/Apply-Efes.ps1" -Path $root -AdoptRules AGENTS.md
    $backup=$applied.Transaction.Backup
    if (-not $backup) {throw 'No recovery copy'}
    $after=[IO.File]::ReadAllText($file)
    [IO.File]::WriteAllText($file,'Later edits')
    $blocked=$false
    try { & "$src/scripts/Restore-Efes.ps1" -Path $root -Backup $backup -Apply } catch { $blocked=$_.Exception.Message -like 'Newer edits*' }
    if (-not $blocked -or [IO.File]::ReadAllText($file) -ne 'Later edits') {throw 'Unsafe rollback'}
    [IO.File]::WriteAllText($file,$after)
    $restored=& "$src/scripts/Restore-Efes.ps1" -Path $root -Backup $backup -Apply
    if (-not $restored.Applied -or [IO.File]::ReadAllText($file) -cne 'Existing notes' -or (Test-Path "$root/docs/efes/manifest.json")) {throw 'Restore failed'}

    # Pure .NET SHA256 (no Get-FileHash dependency in restricted AppContainers)
    if ([IO.File]::ReadAllText($checkpoint) -match 'Get-FileHash') { throw 'Checkpoint.ps1 must not depend on Get-FileHash' }

    & $checkpoint -Path $root -Action Save -Task pilot -Next 'Inspect' -Files AGENTS.md
    & $checkpoint -Path $root -Action Save -Task pilot -Next 'Finish' -Files AGENTS.md
    $state=& $checkpoint -Path $root -Task pilot
    if ($state.next -ne 'Finish' -or $state.stale) {throw 'Failed to resume'}
    if (& $checkpoint -Path $src -Task pilot) {throw 'Cross-project leak'}
    [IO.File]::WriteAllText($file,'Unsaved update')
    if (-not (& $checkpoint -Path $root -Task pilot).stale) {throw 'Modified file not detected'}
    [IO.File]::Delete($file)
    if (-not (& $checkpoint -Path $root -Task pilot).stale) {throw 'Missing stale flag'}
    & $checkpoint -Path $root -Task pilot -Action Finish
    if (& $checkpoint -Path $root -Task pilot) {throw 'Failed to retire'}

    # Git-ignored workspace-local storage stays clean in git status and works via Start-Session.ps1
    if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
        $ignoredRepo=Join-Path ([IO.Path]::GetTempPath()) ('efes-continuity-git-'+[guid]::NewGuid().ToString('N'))
        $unignoredRepo=Join-Path ([IO.Path]::GetTempPath()) ('efes-continuity-unign-'+[guid]::NewGuid().ToString('N'))
        $outsideDir=Join-Path ([IO.Path]::GetTempPath()) ('efes-continuity-out-'+[guid]::NewGuid().ToString('N'))
        $null=New-Item -ItemType Directory $ignoredRepo,$unignoredRepo,$outsideDir
        $oldEfesmapHome=$env:EFESMAP_HOME
        try {
            $env:EFESMAP_HOME=$null
            & git -C $ignoredRepo init -q
            & git -C $ignoredRepo config --local core.autocrlf false
            $null=& "$src/scripts/Apply-Efes.ps1" -Path $ignoredRepo -Goal 'Continuity test'
            [IO.File]::WriteAllText((Join-Path $ignoredRepo 'sample.rs'),'pub fn ping() -> u32 { 1 }')
            & git -C $ignoredRepo add -- .
            & git -C $ignoredRepo -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'init'
            $global:LASTEXITCODE=0
            & $checkpoint -Path $ignoredRepo -Action Save -Task ws -Next 'Workspace local step' -Files AGENTS.md
            if (-not (Test-Path -LiteralPath (Join-Path $ignoredRepo 'docs/memory/checkpoints/.state'))) { throw 'Ignored Git repo must store checkpoint in workspace .state' }
            # Startup can also emit a plain-text map fallback and a separate budget report.
            $started=& $startSession -Path $ignoredRepo |
                Where-Object { $_ -match '^\s*\{' } |
                ForEach-Object { $_ | ConvertFrom-Json } |
                Where-Object { $_.task -eq 'ws' }
            if ($started.next -ne 'Workspace local step' -or $started.stale) { throw 'Start-Session failed to restore workspace checkpoint' }
            if ([IO.File]::Exists($exe)) {
                $null=& $updateMap -Path $ignoredRepo -Daily
                if (-not (Test-Path -LiteralPath (Join-Path $ignoredRepo '.efesmap'))) { throw 'Ignored Git repo must store efesmap cache in workspace .efesmap' }
                $hit=(& $queryMap -Path $ignoredRepo -Query ping) -join "`n"
                if ($hit -notmatch 'sample\.rs:1') { throw "Workspace efesmap query failed: $hit" }
            }
            $dirty=(& git -C $ignoredRepo status --short) -join ''
            $global:LASTEXITCODE=0
            if ($dirty) { throw "Workspace private state leaked into git status: $dirty" }
            & $checkpoint -Path $ignoredRepo -Action Finish -Task ws

            # Fail-closed on unignored Git repo: never create .efesmap or checkpoints inside repo
            & git -C $unignoredRepo init -q
            & git -C $unignoredRepo config --local core.autocrlf false
            [IO.File]::WriteAllText((Join-Path $unignoredRepo 'AGENTS.md'),'rules')
            & git -C $unignoredRepo add -- AGENTS.md
            & git -C $unignoredRepo -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'init'
            $global:LASTEXITCODE=0
            & $checkpoint -Path $unignoredRepo -Action Save -Task fb -Next 'External fallback step' -Files AGENTS.md
            if (Test-Path -LiteralPath (Join-Path $unignoredRepo 'docs/memory/checkpoints')) { throw 'Checkpoint wrote into unignored Git repo' }
            if ((& $checkpoint -Path $unignoredRepo -Task fb).next -ne 'External fallback step') { throw 'External fallback resume failed' }
            & $checkpoint -Path $unignoredRepo -Action Finish -Task fb
            if ([IO.File]::Exists($exe)) {
                $null=& $updateMap -Path $unignoredRepo -Daily
                if (Test-Path -LiteralPath (Join-Path $unignoredRepo '.efesmap')) { throw 'efesmap wrote into unignored Git repo' }
            }
            $dirtyUnign=(& git -C $unignoredRepo status --short) -join ''
            $global:LASTEXITCODE=0
            if ($dirtyUnign) { throw "Unignored repo was dirtied: $dirtyUnign" }

            # Reparse-point safety: never write through a junctioned .efesmap
            if ([IO.File]::Exists($exe) -and [IO.Path]::DirectorySeparatorChar -eq '\') {
                $link=Join-Path $ignoredRepo '.efesmap'
                if (Test-Path -LiteralPath $link) { Remove-Item -LiteralPath $link -Recurse -Force }
                $null=New-Item -ItemType Junction -Path $link -Target $outsideDir
                try {
                    $null=& $updateMap -Path $ignoredRepo -Daily
                    if (Get-ChildItem -LiteralPath $outsideDir -Force) { throw 'efesmap wrote through reparse point' }
                } finally {
                    [IO.Directory]::Delete($link)
                }
            }
        } finally {
            $env:EFESMAP_HOME=$oldEfesmapHome
            foreach ($d in @($ignoredRepo,$unignoredRepo,$outsideDir)) {
                if ((Test-Path -LiteralPath $d) -and (Split-Path -Leaf $d) -match '^efes-continuity-(git|unign|out)-[a-f0-9]{32}$') {
                    Remove-Item -LiteralPath $d -Recurse -Force
                }
            }
        }
    }
    'PASS guarded rollback and private checkpoint isolation, update, drift and retirement'
} finally {
    if ((Resolve-Path $root).ProviderPath -eq $root -and (Split-Path -Leaf $root) -match '^efes-continuity-[a-f0-9]{32}$') { Remove-Item -LiteralPath $root -Recurse -Force }
}
