function Invoke-Checked([string] $File, [string[]] $Argv, [string] $Directory) {
    $result = Invoke-BenchmarkProcess $File $Argv $Directory 180
    if ($result.exitCode -ne 0) { throw "$File failed ($($result.exitCode)): $($result.stderr) $($result.stdout)" }
    $result.stdout.Trim()
}

function Invoke-BenchmarkPatch([string] $Path, [string] $Directory) {
    $patch = [IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
    $result = Invoke-BenchmarkProcess $git @('-c', 'core.autocrlf=false', 'apply', '-') $Directory 30 @{} $patch
    if ($result.exitCode -ne 0) { throw "Git could not apply $([IO.Path]::GetFileName($Path)): $($result.stderr)" }
}

function New-TaskTemplate($Task, [string] $Source) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $dest = Join-Path $Root "template-$($Task.id)"
    $null = [IO.Directory]::CreateDirectory($dest)
    $archive = "$dest.zip"
    $null = Invoke-Checked $git @('-c', 'core.autocrlf=false', 'archive', '--format=zip', '-o', $archive, $Task.revision) $Source
    [IO.Compression.ZipFile]::ExtractToDirectory($archive, $dest)
    [IO.File]::Delete($archive)
    $null = Invoke-Checked $git @('init', '--quiet') $dest
    $null = Invoke-Checked $git @('config', 'core.autocrlf', 'false') $dest
    $seed = Join-Path $taskRoot "$($Task.id)/seed.patch"
    if (Test-Path -LiteralPath $seed) { Invoke-BenchmarkPatch $seed $dest }
    $null = Invoke-Checked $git @('add', '--all', '--force') $dest
    $tree = Invoke-Checked $git @('write-tree') $dest
    # A parentless object keeps the upstream solution and seed delta out of the agent's Git history.
    $commit = Invoke-Checked $git @('-c', 'user.name=EFES Benchmark', '-c', 'user.email=fixture@example.invalid',
        'commit-tree', $tree, '-m', "Benchmark starting snapshot: $($Task.id)") $dest
    $null = Invoke-Checked $git @('checkout', '--quiet', '--detach', $commit) $dest
    [pscustomobject]@{ path = $dest; tree = $tree; commit = $commit; seconds = [math]::Round($timer.Elapsed.TotalSeconds, 3) }
}

function New-TaskCopy($Template, [string] $Destination) {
    $null = Invoke-Checked $git @('clone', '--quiet', '--no-hardlinks', '--no-checkout', $Template.path, $Destination) $Root
    $null = Invoke-Checked $git @('config', 'core.autocrlf', 'false') $Destination
    $null = Invoke-Checked $git @('checkout', '--quiet', '--detach', $Template.commit) $Destination
    $null = Invoke-Checked $git @('remote', 'remove', 'origin') $Destination
    Assert-BenchmarkPair $Template.tree (Invoke-Checked $git @('write-tree') $Destination)
    if (Invoke-Checked $git @('status', '--porcelain', '--untracked-files=all') $Destination) {
        throw 'Starting source mismatch: initial copy has working-tree changes.'
    }
}

function Set-TaskContext($Task, [string] $Repo, [string] $Arm) {
    if ($Profile -eq 'Graphify') { return Set-GraphifyTaskContext $Task $Repo $Arm }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $rulesPath = Join-Path $Repo 'AGENTS.md'
    $paths = [Collections.Generic.List[string]]::new()
    $paths.Add('AGENTS.md')
    $mapSeconds = $null
    $checkpointSeconds = $null
    $mapDirect = 'not-configured'
    Add-Content -LiteralPath (Join-Path $Repo '.git/info/exclude') -Value @('/.agents/', '/.bench-tmp/', '/graphify-out/',
        '/BENCHMARK-REPO-MAP.md', '/BENCHMARK-HANDOFF.md', '/docs/memory/checkpoints/')
    $null = [IO.Directory]::CreateDirectory((Join-Path $Repo '.bench-tmp'))

    if ($Task.repo -eq 'efes') {
        $rules = [IO.File]::ReadAllText($rulesPath)
        $rules = [regex]::Replace($rules, '(?ms)^## 9\. External tools\r?\n.*?(?=^## 10\.)', '')
        $rules = [regex]::Replace($rules, '(?m)^Read at start:.*$', 'Read docs/memory/context.md and docs/memory/progress.md at startup. The supplied task is a standalone fixture. Record the handoff in your final response.')
        if ($Arm -eq 'baseline') { $rules += "`nRead docs/memory/decisions.md at startup too." }
    } else {
        $rules = "# Project instructions`n`nClick is a Python command-line interface toolkit. Use the existing project's conventions and regression runner (python -m pytest). Read CONTRIBUTING.rst if relevant. Keep edits scoped to the task.`n"
    }
    if ($Arm -eq 'baseline') {
        $rules += "`nUse targeted repository search and read the files needed to implement and test the task."
    } else {
        $skillPath = '.agents/skills/efficient-codebase-navigation/SKILL.md'
        $paths.Add($skillPath)
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent (Join-Path $Repo $skillPath)))
        Copy-Item -LiteralPath (Join-Path $Project 'skills/efficient-codebase-navigation/SKILL.md') -Destination (Join-Path $Repo $skillPath)
        $rules += "`nUse the efficient-codebase-navigation skill at $skillPath. Use the lightweight repository map before source discovery."
        if ($Task.repo -eq 'efes') {
            $rules += "`nThe repository map is docs/architecture/repo-map.md. A code index is unavailable for this fixture."
        } else {
            $mapPath = 'BENCHMARK-REPO-MAP.md'
            $paths.Add($mapPath)
            [IO.File]::WriteAllText((Join-Path $Repo $mapPath), "# Repository map`n`n- src/click/ contains the command framework, parameter types, and CLI testing tools.`n- tests/ contains upstream pytest tests.`n- pyproject.toml and uv.lock define dependencies and tests.`n")
            if ($graphify) {
                $rules += "`nThe repository map is $mapPath. Query an available index once with & '.agents/skills/efes-code-map/Query-CodeMap.ps1' -Query '<symbol>'. Fall back to targeted search on a miss, stale map, or denial."
                $helper = Join-Path $Repo '.agents/skills/efes-code-map'
                $null = [IO.Directory]::CreateDirectory($helper)
                foreach ($file in @('Query-CodeMap.ps1', 'GraphifyCli.ps1')) {
                    $paths.Add(".agents/skills/efes-code-map/$file")
                    Copy-Item -LiteralPath (Join-Path $Project "skills/efes-code-map/$file") -Destination $helper
                }
                $build = Invoke-BenchmarkProcess $graphify @('extract', '.', '--code-only') $Repo 120
                $mapSeconds = $build.seconds
                [IO.File]::WriteAllText("$Repo-map-build.txt", $build.stdout + $build.stderr)
                if ($build.exitCode -eq 0) {
                    if ($Task.map -eq 'stale') {
                        $graphFile = Get-Item -LiteralPath (Join-Path $Repo 'graphify-out/graph.json')
                        [IO.File]::SetLastWriteTimeUtc((Join-Path $Repo 'src/click/testing.py'), $graphFile.LastWriteTimeUtc.AddMinutes(1))
                    }
                    $query = Invoke-BenchmarkProcess $pwsh @('-NoProfile', '-File',
                        '.agents/skills/efes-code-map/Query-CodeMap.ps1', '-Query', $Task.probe) $Repo 60
                    $mapDirect = if ($query.exitCode -eq 0) { 'hit' } elseif ($query.stdout -match 'Map is stale') { 'stale' } else { 'failed' }
                } else { $mapDirect = 'build-failed' }
            } else {
                $rules += "`nThe repository map is $mapPath. A code index is unavailable for this fixture."
                $mapDirect = 'dependency-unavailable'
            }
        }
    }

    $milestone = Join-Path $taskRoot "$($Task.id)/milestone.md"
    if (Test-Path -LiteralPath $milestone) {
        $render = [Diagnostics.Stopwatch]::StartNew()
        $facts = [IO.File]::ReadAllText($milestone)
        if ($Arm -eq 'optimized') {
            $resume = 'docs/memory/checkpoints/click-cleanup.md'
            $rev = Invoke-Checked $git @('rev-parse', '--short', 'HEAD') $Repo
            $now = [DateTime]::UtcNow.ToString('o')
            $facts = "---`nschema_version: 1`ntask: click-cleanup`nupdated_utc: $now`nrepo: click`nbranch: HEAD`nrevision: $rev`nworking_tree: dirty (1 file)`nsource_agent: benchmark-fixture`n---`n`n" + $facts
        } else { $resume = 'BENCHMARK-HANDOFF.md' }
        $paths.Add($resume)
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent (Join-Path $Repo $resume)))
        [IO.File]::WriteAllText((Join-Path $Repo $resume), $facts)
                $rules += "`nResume from $resume before editing. Verify the milestone facts in source."
        if ($Arm -eq 'optimized') {
            $rules += ' Compare the checkpoint branch, revision, and worktree state with live Git before using it.'
        }
        $checkpointSeconds = [math]::Round($render.Elapsed.TotalSeconds, 3)
    }
    [IO.File]::WriteAllText($rulesPath, $rules + "`n")
    $null = Invoke-Checked $git @('add', '--', 'AGENTS.md') $Repo
    $hashes = @{}
    foreach ($path in $paths) { $hashes[$path] = (Get-FileHash -LiteralPath (Join-Path $Repo $path)).Hash }
    [pscustomobject]@{
        paths = $hashes; seconds = [math]::Round($timer.Elapsed.TotalSeconds, 3)
        mapSeconds = $mapSeconds; checkpointSeconds = $checkpointSeconds; mapDirect = $mapDirect
    }
}

function Get-TaskEnvironment($Task, [string] $Repo) {
    $temp = "$Repo-bench-tmp"
    $null = [IO.Directory]::CreateDirectory($temp)
    $vars = @{ TEMP = $temp; TMP = $temp; NO_COLOR = '1'; PYTHONDONTWRITEBYTECODE = '1' }
    if ($Task.repo -eq 'click') {
        $vars.PYTHONPATH = Join-Path $Repo 'src'
        $vars.PATH = (Split-Path -Parent $Python) + [IO.Path]::PathSeparator + $env:PATH
    }
    $vars
}

function Invoke-TaskChecks($Task, [string] $Repo, [switch] $OnlyJudge) {
    $environment = Get-TaskEnvironment $Task $Repo
    $folder = Join-Path $taskRoot $Task.id
    $checks = if ($Task.repo -eq 'efes') {
        [pscustomobject]@{ name='judge'; file=$pwsh; args=@('-NoProfile', '-File', (Join-Path $folder 'grade.ps1'), '-Repo', $Repo) }
        if (-not $OnlyJudge) {
            foreach ($exe in @($pwsh, $windowsPowerShell)) {
                [pscustomobject]@{ name="regression-$(Split-Path -Leaf $exe)"; file=$exe; args=@('-NoProfile', '-File', 'tests/Test-Efes.ps1') }
            }
        }
    } else {
        [pscustomobject]@{ name='judge'; file=$Python; args=@('-m', 'pytest', '-q', (Join-Path $folder 'test_grade.py')) }
        if (-not $OnlyJudge) { [pscustomobject]@{ name='regression-pytest'; file=$Python; args=@('-m', 'pytest', '-q', 'tests') } }
    }
    foreach ($check in $checks) {
        $checkEnvironment = $environment.Clone()
        if ($check.file -eq $windowsPowerShell) { $checkEnvironment.PSModulePath = $null }
        $result = Invoke-BenchmarkProcess $check.file $check.args $Repo 180 $checkEnvironment
        [pscustomobject]@{
            name=$check.name; invocation=@((Split-Path -Leaf $check.file)) + $check.args
            exitCode=$result.exitCode; timedOut=$result.timedOut; seconds=$result.seconds
            output=($result.stdout + $result.stderr).Trim()
        }
    }
}

function Get-CandidateScope($Task, [string] $Repo, $Context) {
    foreach ($path in $Context.paths.Keys) {
        $full = Join-Path $Repo $path
        if (-not (Test-Path -LiteralPath $full -PathType Leaf) -or (Get-FileHash -LiteralPath $full).Hash -cne $Context.paths[$path]) {
            return [pscustomobject]@{ valid=$false; reason="Guidance changed: $path"; changed=@() }
        }
    }
    $changed = @(Invoke-Checked $git @('-c', 'core.quotepath=false', 'diff', '--name-only', 'HEAD') $Repo) -split '\r?\n' |
        Where-Object { $_ -and $_ -cnotin $Context.paths.Keys }
    $untracked = @(Invoke-Checked $git @('-c', 'core.quotepath=false', 'ls-files', '--others', '--exclude-standard') $Repo) -split '\r?\n' |
        Where-Object { $_ }
    $all = @($changed) + @($untracked)
    $testFile = $Task.files[1]
    $alternate = @($all | Where-Object { $_ -cin $Task.alternateTests })
    if ($testFile -cnotin $all -and $alternate.Count -eq 1) { $testFile = $alternate[0] }
    $files = @($Task.files[0], $testFile)
    $unexpected = @($all | Where-Object { $_ -cnotin $files })
    $missing = @($files | Where-Object { $_ -cnotin $all })
    $notFiles = @($files | Where-Object {
        $item = Get-Item -LiteralPath (Join-Path $Repo $_) -Force -ErrorAction SilentlyContinue
        -not $item -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
    })
    $testDelta = if (-not $missing.Count -and -not $notFiles.Count) {
        Invoke-Checked $git @('diff', '--unified=0', 'HEAD', '--', $testFile) $Repo
    }
    $hasAssertion = Test-RegressionTestDelta $Task.repo $testDelta
    [pscustomobject]@{
        valid = ($unexpected.Count + $missing.Count + $notFiles.Count) -eq 0 -and $hasAssertion
        reason = "Unexpected files: $($unexpected -join ', '); missing changes: $($missing -join ', '); invalid paths: $($notFiles -join ', '); added assertion: $hasAssertion"
        changed = $all
        files = $files
    }
}

function Invoke-CandidateChecks($Task, $Template, [string] $Submission, [string[]] $Files, [string] $GradeRepo) {
    New-TaskCopy $Template $GradeRepo
    Copy-Item -LiteralPath (Join-Path $Submission $Files[0]) -Destination (Join-Path $GradeRepo $Files[0])
    $trustedResults = @(Invoke-TaskChecks $Task $GradeRepo)
    Copy-Item -LiteralPath (Join-Path $Submission $Files[1]) -Destination (Join-Path $GradeRepo $Files[1])
    $submittedResults = @(Invoke-TaskChecks $Task $GradeRepo)
    $submittedResults | ForEach-Object { $_.name = "submitted-$($_.name)" }
    $trustedResults + $submittedResults
}
