param([string] $Repo)

$ErrorActionPreference = 'Stop'
if (-not $Repo) { throw 'Supply the EFES checkout with -Repo.' }
$apply = Join-Path (Resolve-Path -LiteralPath $Repo).Path 'scripts/Apply-Efes.ps1'
$temp = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName.TrimEnd([IO.Path]::DirectorySeparatorChar)
$root = [IO.Directory]::CreateDirectory((Join-Path $temp ('efes-skip-map grade ' + [Guid]::NewGuid().ToString('N')))).FullName
$originalPath = $env:PATH

try {
    $project = [IO.Directory]::CreateDirectory((Join-Path $root 'starter project')).FullName
    $bin = [IO.Directory]::CreateDirectory((Join-Path $root 'local bin')).FullName
    $calls = Join-Path $bin 'calls.txt'
    [IO.File]::WriteAllText((Join-Path $project 'Example.ps1'), 'Write-Output "Hello"')
    [IO.File]::WriteAllText((Join-Path $bin 'graph.json'), '{"nodes":[{"id":"Example"}]}')
    [IO.File]::WriteAllText((Join-Path $bin 'manifest.json'), '{"Example.ps1":{"mtime":0}}')
    [IO.File]::WriteAllText((Join-Path $bin '.graphify_root'), '.')

    if ([IO.Path]::DirectorySeparatorChar -eq '\') {
        $stub = Join-Path $bin 'graphify.cmd'
        [IO.File]::WriteAllLines($stub, @(
            '@echo off',
            'echo %~1>>"%~dp0calls.txt"',
            'if "%~1"=="--version" exit /b 0',
            'if not "%~1"=="extract" exit /b 2',
            ':find_output',
            'shift /1',
            'if "%~1"=="" exit /b 3',
            'if not "%~1"=="--out" goto find_output',
            'mkdir "%~2\graphify-out" || exit /b 4',
            'copy /Y "%~dp0graph.json" "%~2\graphify-out\graph.json" >nul || exit /b 5',
            'copy /Y "%~dp0manifest.json" "%~2\graphify-out\manifest.json" >nul || exit /b 6',
            'copy /Y "%~dp0.graphify_root" "%~2\graphify-out\.graphify_root" >nul || exit /b 7',
            'exit /b 0'
        ))
    } else {
        $stub = Join-Path $bin 'graphify'
        $lines = @(
            '#!/bin/sh',
            'bin=${0%/*}',
            'printf "%s\n" "$1" >> "$bin/calls.txt"',
            '[ "$1" = --version ] && exit 0',
            '[ "$1" = extract ] || exit 2',
            'while [ "$#" -gt 0 ] && [ "$1" != --out ]; do shift; done',
            '[ "$#" -ge 2 ] || exit 3',
            '/bin/mkdir "$2/graphify-out" && /bin/cp "$bin/graph.json" "$bin/manifest.json" "$bin/.graphify_root" "$2/graphify-out/"'
        )
        [IO.File]::WriteAllText($stub, ($lines -join "`n") + "`n")
        & chmod +x $stub
        if ($LASTEXITCODE -ne 0) { throw 'Could not make the local Graphify stub executable.' }
    }

    $env:PATH = $bin
    $output = Join-Path $project 'graphify-out'
    $skipped = & $apply -Path $project -Goal 'Exercise the optional map build.' -SkipCodeMap
    if ($skipped.Map.Status -cne 'skipped' -or $skipped.Map.Reason -cne 'Code map setup was skipped by request.' -or
        $null -ne $skipped.Map.NextAction) { throw 'The skipped map report does not match the requested contract.' }
    $skipCalls = if ([IO.File]::Exists($calls)) { [IO.File]::ReadAllLines($calls) }
    if ($skipped.Graphify.Status -ne 'available' -or $skipped.Graphify.Executable -ne $stub -or
        $skipCalls -cnotcontains '--version' -or $skipCalls -ccontains 'extract') {
        throw 'The skip invocation must verify the available Graphify CLI without invoking extraction.'
    }
    if (Test-Path -LiteralPath $output) { throw 'Skipping created graphify-out.' }
    if ($skipped.Conflicts.Count -ne 0) { throw 'Skipping the map caused an unexpected starter conflict.' }
    foreach ($path in @('AGENTS.md', 'CLAUDE.md', 'docs/memory/context.md', '.gitignore', '.graphifyignore',
        '.agents/skills/efes-code-map/Query-CodeMap.ps1', '.claude/skills/smart-routing/SKILL.md')) {
        if (-not [IO.File]::Exists((Join-Path $project $path))) { throw "Skipping the map omitted $path." }
    }
    if ([IO.File]::ReadAllText((Join-Path $project 'docs/memory/context.md')) -notmatch 'Exercise the optional map build\.') {
        throw 'Skipping the map prevented saving the supplied goal.'
    }
    Write-Output 'PASS skip reports its reason, verifies the CLI only, and writes normal starter files'

    $default = & $apply -Path $project
    $graph = Join-Path $output 'graph.json'
    $defaultCalls = [IO.File]::ReadAllLines($calls)
    if ($default.Map.Status -cne 'ready' -or -not [IO.File]::Exists($graph) -or
        $defaultCalls -cnotcontains 'extract') {
        throw "Omitting the switch should build a map. Status=[$($default.Map.Status)] Reason=[$($default.Map.Reason)] Calls=[$($defaultCalls -join ',')]"
    }

    $hash = (Get-FileHash -LiteralPath $graph).Hash
    [IO.File]::WriteAllText($calls, '')
    $existingSkip = & $apply -Path $project -SkipCodeMap
    $explicitFalse = & $apply -Path $project -SkipCodeMap:$false
    if ($existingSkip.Map.Status -cne 'skipped' -or $explicitFalse.Map.Status -cne 'existing' -or
        (Get-FileHash -LiteralPath $graph).Hash -cne $hash -or
        [IO.File]::ReadAllLines($calls) -ccontains 'extract') {
        throw 'Skip must preserve existing output, and explicit false must use the normal existing-map path.'
    }
    Write-Output 'PASS default builds a map, skip preserves it, and explicit false follows the default path'

    [IO.File]::Move($stub, "$stub-source")
    if ([IO.Path]::DirectorySeparatorChar -eq '\') {
        [IO.File]::WriteAllLines((Join-Path $bin 'uv.cmd'), @(
            '@echo off',
            'if not "%*"=="tool install graphifyy" exit /b 2',
            'echo install>>"%~dp0calls.txt"',
            'copy /Y "%~dp0graphify.cmd-source" "%~dp0graphify.cmd" >nul'
        ))
    } else {
        $manager = Join-Path $bin 'uv'
        $lines = @(
            '#!/bin/sh',
            '[ "$*" = "tool install graphifyy" ] || exit 2',
            'bin=${0%/*}',
            'printf "install\n" >> "$bin/calls.txt"',
            '/bin/cp -p "$bin/graphify-source" "$bin/graphify"'
        )
        [IO.File]::WriteAllText($manager, ($lines -join "`n") + "`n")
        $env:PATH = $originalPath
        & chmod +x $manager
        if ($LASTEXITCODE -ne 0) { throw 'Could not make the local package-manager stub executable.' }
        $env:PATH = $bin
    }
    $installProject = [IO.Directory]::CreateDirectory((Join-Path $root 'install project')).FullName
    $missing = & $apply -Path $installProject -SkipCodeMap
    if ($missing.Graphify.Status -cne 'missing' -or $missing.Map.Status -cne 'skipped' -or [IO.File]::Exists($stub)) {
        throw 'Skipping with a missing CLI must report missing separately and wait for install consent.'
    }
    [IO.File]::WriteAllText($calls, '')
    $installed = & $apply -Path $installProject -SkipCodeMap -InstallGraphify
    if ($installed.Graphify.Status -cne 'installed' -or $installed.Map.Status -cne 'skipped' -or
        ([IO.File]::ReadAllLines($calls) -join ',') -cne 'install,--version' -or
        (Test-Path -LiteralPath (Join-Path $installProject 'graphify-out'))) {
        throw 'Skipping the map must still install and verify Graphify with consent.'
    }
    Write-Output 'PASS skip retains missing CLI reporting and consent-based installation'
} finally {
    $env:PATH = $originalPath
    $resolved = (Resolve-Path -LiteralPath $root).Path
    if ((Split-Path -Parent $resolved) -cne $temp) { throw "Unexpected grader directory $resolved" }
    [IO.Directory]::Delete($resolved, $true)
}
