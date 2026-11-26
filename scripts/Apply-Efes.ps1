[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Path,
    [string] $Goal
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$source = Split-Path -Parent $PSScriptRoot
$project = Get-Item -LiteralPath $Path -Force
if (-not $project.PSIsContainer -or ($project.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Choose a real project folder.'
}
$root = $project.FullName
$added = [System.Collections.Generic.List[string]]::new()
$preserved = [System.Collections.Generic.List[string]]::new()
$conflicts = [System.Collections.Generic.List[string]]::new()

$git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$gitWorktree = $false
if ($git) {
    $gitWorktree = & {
        # Windows PowerShell reports a native stderr message as an error record.
        $ErrorActionPreference = 'SilentlyContinue'
        (& $git.Source -C $root rev-parse --is-inside-work-tree 2>$null) -eq 'true'
    }
}
$deleted = @()
if ($gitWorktree) {
    $deleted += @(& $git.Source -C $root ls-files --deleted)
    $deleted += @(& $git.Source -C $root diff --cached --no-renames --name-only --diff-filter=D --relative -- .)
}

function Get-ProjectItem([string] $Relative) {
    Get-Item -LiteralPath (Join-Path $root $Relative) -Force -ErrorAction SilentlyContinue
}

function Assert-RegularItem($Item, [bool] $Directory) {
    if ($null -ne $Item -and (
        $Item.PSIsContainer -ne $Directory -or
        ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)
    )) {
        throw "Incompatible path: $($Item.FullName)"
    }
}

function Resolve-ProjectPath([string] $Relative, [switch] $CreateParents) {
    $parent = $root
    $parts = $Relative.Split('/')
    for ($index = 0; $index -lt ($parts.Length - 1); $index++) {
        $parent = Join-Path $parent $parts[$index]
        $item = Get-Item -LiteralPath $parent -Force -ErrorAction SilentlyContinue
        Assert-RegularItem $item $true
        if (-not $item) {
            if (-not $CreateParents) { return }
            $null = [IO.Directory]::CreateDirectory($parent)
        }
    }
    Join-Path $parent $parts[-1]
}

function Add-ProjectFile([string] $Relative, [string] $Text) {
    if ($deleted -contains $Relative) { $conflicts.Add($Relative); return }
    try {
        $destination = Resolve-ProjectPath $Relative -CreateParents
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $false
        if ($item) { $preserved.Add($Relative); return }
        $stream = [IO.File]::Open($destination, [IO.FileMode]::CreateNew)
        try {
            $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
            $stream.Write($bytes, 0, $bytes.Length)
        } finally { $stream.Dispose() }
        $added.Add($Relative)
    } catch { Write-Verbose $_.Exception.Message; $conflicts.Add($Relative) }
}

function Add-ProjectSkill($Skill, [string] $Relative) {
    if ($deleted -like "$Relative/*") { $conflicts.Add($Relative); return }
    try {
        $destination = Resolve-ProjectPath $Relative -CreateParents
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $true
        $files = Get-ChildItem -LiteralPath $Skill.FullName -File -Recurse -Force
        if ($item) {
            foreach ($file in $files) {
                $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
                $installedPath = Resolve-ProjectPath "$Relative/$suffix"
                $installed = if ($installedPath) { Get-Item -LiteralPath $installedPath -Force -ErrorAction SilentlyContinue }
                Assert-RegularItem $installed $false
                if (-not $installed -or
                    (Get-FileHash -LiteralPath $installed.FullName).Hash -ne
                    (Get-FileHash -LiteralPath $file.FullName).Hash) {
                    $conflicts.Add($Relative)
                    return
                }
            }
            $preserved.Add($Relative)
            return
        }
        $stage = Join-Path (Split-Path -Parent $destination) ('.efes-' + [Guid]::NewGuid().ToString('N'))
        $null = [IO.Directory]::CreateDirectory($stage)
        try {
            foreach ($file in $files) {
                $suffix = $file.FullName.Substring($Skill.FullName.Length + 1)
                $target = Join-Path $stage $suffix
                $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $target))
                [IO.File]::Copy($file.FullName, $target, $false)
            }
            [IO.Directory]::Move($stage, $destination)
        } finally {
            Remove-StagingFolder $stage
        }
        $added.Add($Relative)
    } catch { Write-Verbose $_.Exception.Message; $conflicts.Add($Relative) }
}

function Remove-StagingFolder([string] $Stage) {
    $staged = Get-Item -LiteralPath $Stage -Force -ErrorAction SilentlyContinue
    Assert-RegularItem $staged $true
    if ($staged -and (Resolve-Path -LiteralPath $Stage).ProviderPath -eq $Stage) {
        Remove-Item -LiteralPath $Stage -Recurse -Force
    }
}

function Test-GraphNodes([string] $GraphFile) {
    $nodes = (Get-Content -LiteralPath $GraphFile -Raw | ConvertFrom-Json).nodes
    return ($nodes -is [array] -and $nodes.Length -gt 0)
}

function Initialize-CodeMap {
    $pending = { param($Reason, $Next) [pscustomobject]@{ Status = 'pending'; Reason = $Reason; NextAction = $Next } }
    $graphify = Get-Command graphify -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $graphify) {
        return & $pending 'Graphify is missing.' 'Make the Graphify executable available, then build the map.'
    }
    try {
        $output = Get-ProjectItem 'graphify-out'
        Assert-RegularItem $output $true
        if ($output) {
            $graph = Get-ProjectItem 'graphify-out/graph.json'
            Assert-RegularItem $graph $false
            if ($graph -and (Test-GraphNodes $graph.FullName)) {
                return [pscustomobject]@{ Status = 'existing'; Reason = 'Project map preserved.'; NextAction = 'Refresh the map before use if its freshness is unknown.' }
            }
            return & $pending 'An existing Graphify output folder has no usable map.' 'Inspect the project output and retry the map build.'
        }

        if ($gitWorktree) {
            if (($deleted -like 'graphify-out/*') -or (& $git.Source -C $root ls-files -- graphify-out/)) {
                return & $pending 'The generated output path contains tracked changes.' 'Review the tracked graphify-out files before building a map.'
            }
            & $git.Source -C $root check-ignore --quiet --no-index -- graphify-out/
            if ($LASTEXITCODE -ne 0) {
                return & $pending 'Git can stage the generated map.' 'Exclude /graphify-out/ using the project ignore rules, then apply Efes again.'
            }
        }

        $stage = Join-Path $root ('.efes-map-' + [Guid]::NewGuid().ToString('N'))
        $null = [IO.Directory]::CreateDirectory($stage)
        $previousOutput = $env:GRAPHIFY_OUT
        $env:GRAPHIFY_OUT = 'graphify-out'
        try {
            Push-Location -LiteralPath $root
            try {
                $null = & $graphify.Source extract . --code-only --out $stage 2>&1
                $exitCode = $LASTEXITCODE
            } finally { Pop-Location }
            $stagedGraph = Join-Path $stage 'graphify-out/graph.json'
            if ($exitCode -ne 0 -or -not (Test-Path -LiteralPath $stagedGraph -PathType Leaf) -or
                -not (Test-GraphNodes $stagedGraph)) {
                return & $pending 'Graphify produced no usable graph.' 'Check for supported source files and retry setup when code is available.'
            }
            [IO.Directory]::Move((Join-Path $stage 'graphify-out'), (Join-Path $root 'graphify-out'))
            return [pscustomobject]@{ Status = 'ready'; Reason = 'A local code map was built.'; NextAction = 'Refresh it after source changes before querying.' }
        } finally {
            $env:GRAPHIFY_OUT = $previousOutput
            Remove-StagingFolder $stage
        }
    } catch {
        Write-Verbose $_.Exception.Message
        return & $pending 'Graphify setup could not read or write its output safely.' 'Inspect graphify-out and run the code map skill when the path is ready.'
    }
}

foreach ($name in @('AGENTS.md', 'CLAUDE.md')) {
    Add-ProjectFile $name ([IO.File]::ReadAllText((Join-Path $source "templates/project/$name")))
}
if ([string]::IsNullOrWhiteSpace($Goal)) { $Goal = 'Confirm the project goal with the user.' }
Add-ProjectFile 'docs/memory/context.md' "# Context`n`n$Goal`n"
Add-ProjectFile 'docs/memory/progress.md' "# Progress`n`nSetup started.`n`nNext action: Choose the first useful step toward the goal.`n"
Add-ProjectFile 'docs/memory/decisions.md' "# Decisions`n`nRecord decisions here when they affect future work.`n"
Add-ProjectFile '.gitignore' "/graphify-out/`n"
Add-ProjectFile '.graphifyignore' ".agents/`n.claude/`ngraphify-out/`n"
Add-ProjectFile 'docs/efes/ponytail-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $source 'skills/licenses/ponytail.txt')))
Add-ProjectFile 'docs/efes/superpowers-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $source 'skills/superpowers/LICENSE')))

$skillRoot = Join-Path $source 'skills'
$skills = @(Get-Item -LiteralPath @(
    (Join-Path $skillRoot 'grilling'),
    (Join-Path $skillRoot 'ponytail'),
    (Join-Path $skillRoot 'efes-code-map'),
    (Join-Path $skillRoot 'smart-routing'),
    (Join-Path $skillRoot 'starter-check'),
    (Join-Path $skillRoot 'wrap-session')
))
$skills += @(Get-ChildItem -LiteralPath (Join-Path $skillRoot 'superpowers') -Directory)
foreach ($skill in $skills) {
    foreach ($layout in @('.agents/skills', '.claude/skills')) {
        Add-ProjectSkill $skill "$layout/$($skill.Name)"
    }
}

[pscustomobject]@{
    Added = $added.ToArray()
    Preserved = $preserved.ToArray()
    Conflicts = $conflicts.ToArray()
    Map = Initialize-CodeMap
}
