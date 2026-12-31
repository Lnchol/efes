$ErrorActionPreference = 'Stop'
$source = Split-Path $PSScriptRoot
$exe = Join-Path $source 'tools/efesmap/target/release/efesmap'
if ($env:OS -eq 'Windows_NT') { $exe += '.exe' }
if (![IO.File]::Exists($exe)) { throw 'Build efesmap in release mode first.' }
$root = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ('advice-' + [guid]::NewGuid().ToString('N')))).FullName
$previous = $env:EFESMAP_HOME
try {
    $env:EFESMAP_HOME = Join-Path $root '.efesmap'
    [IO.File]::WriteAllText("$root/src.rs",'fn sum() {}')
    [IO.File]::WriteAllText("$root/test_sum.rs",'fn check() { sum(); }')
    [IO.File]::WriteAllText("$root/.gitignore","/.efesmap/`n")
    & git -C $root init -q
    & git -C $root config core.autocrlf false
    & git -C $root add .gitignore src.rs test_sum.rs
    & git -C $root -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
    if ($LASTEXITCODE) { throw 'Unable to set up test repository.' }
    $branch = & git -C $root branch --show-current
    [IO.File]::AppendAllText("$root/src.rs","`n// change")
    Push-Location -LiteralPath $root
    try {
        $null = & $exe index
        if ($LASTEXITCODE) { throw 'Index failed.' }
    } finally { Pop-Location }

    # Use the release under test without replacing the user's installed binary.
    $wrapper = [IO.File]::ReadAllText((Join-Path $source 'skills/efes-code-map/Query-CodeMap.ps1'))
    $wrapper = $wrapper.Replace('$exe = Join-Path $localData ''EFES/bin/efesmap''', '$exe = $fixtureExe')
    $fixtureExe = $exe -replace '\.exe$',''
    $query = [scriptblock]::Create($wrapper)
    $hits = & $query -Path $root -Query 'sum'
    if (!($hits -match 'src.rs:1')) { throw 'Expected a definition from the current map.' }
    [IO.File]::WriteAllText("$root/long.rs", ("fn another() {}`n" * 50))
    if (!((& $query -Path $root -Query 'sum') -match 'Stale map')) { throw 'A new file must invalidate the current snapshot.' }
    Push-Location -LiteralPath $root
    try { $null = & $exe daily } finally { Pop-Location }
    if (!((& $query -Path $root -Query 'another') -match 'Partial results')) { throw 'Missing truncation notice.' }
    $note = 'Use integer sums ' + [char]0x03B1 + [char]0x011F
    $record = @{id='local';kind='decision';note=$note;files=@('src.rs')} | ConvertTo-Json -Compress
    $saved = & $query -Path $root -Operation remember -Query $record
    if ($saved.records -ne 1) { throw 'Save failed.' }
    if ((& $query -Path $root -Operation recall -Query 'sum').active[0].note -cne $note) { throw 'UTF-8 transport failed.' }
    $report = & $query -Path $root -Operation advise -Query '{"diff":true,"reads":["src.rs"]}'
    if ($report.tests -notcontains 'test_sum.rs' -or $report.evidence_ids -notcontains 'local' -or $report.duplicates -ne 1) { throw 'Diff or evidence failure.' }
    & git -C $root checkout -qb alternate
    if ((& $query -Path $root -Operation recall -Query 'sum').active.Count) { throw 'Evidence leaked across branches.' }
    & git -C $root checkout -q $branch
    if ((& $query -Path $root -Operation recall -Query 'sum').active.Count -ne 1) { throw 'Branch record missing.' }
    $null = & $query -Path $root -Operation forget -Query local
    if ((& $query -Path $root -Operation recall -Query 'sum').active.Count) { throw 'Record was not forgotten.' }
    if ((& git -C $root status --short) -match 'efesmap') { throw 'Private evidence leaked into Git.' }
    'PASS advice wrapper, Git diff, branch isolation, private evidence and retirement'
} finally {
    $env:EFESMAP_HOME = $previous
    if ((Split-Path $root -Leaf) -match '^advice-[0-9a-f]{32}$') { Remove-Item -LiteralPath $root -Recurse -Force }
}
