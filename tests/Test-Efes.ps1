param([switch] $WithGraphify)

$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $PSScriptRoot
$apply = Join-Path $source 'scripts/Apply-Efes.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('efes-test-' + [Guid]::NewGuid().ToString('N'))
$null = [IO.Directory]::CreateDirectory($root)
$originalPath = $env:PATH

function Assert-True($Condition, $Message) {
    if (-not $Condition) { throw $Message }
}

try {
    $env:PATH = ''
    $fresh = (New-Item -ItemType Directory -Path (Join-Path $root 'new project')).FullName
    $first = & $apply -Path $fresh -Goal 'Plot a CSV with spaces.'
    Assert-True ($first.Map.Status -eq 'pending') 'Missing Graphify should leave the map pending.'
    Assert-True ($first.Map.NextAction) 'A pending map needs a next action.'
    Assert-True ($first.Conflicts.Count -eq 0) 'A fresh folder should have no conflicts.'
    $required = @(
        'AGENTS.md', 'CLAUDE.md',
        'docs/memory/context.md', 'docs/memory/progress.md', 'docs/memory/decisions.md'
    )
    foreach ($file in $required) {
        Assert-True (Test-Path -LiteralPath (Join-Path $fresh $file) -PathType Leaf) "Missing $file."
    }
    $context = Get-Content -LiteralPath (Join-Path $fresh 'docs/memory/context.md') -Raw
    Assert-True ($context.Contains('Plot a CSV with spaces.')) 'The handoff must record the goal.'
    foreach ($name in @('grilling', 'ponytail', 'using-superpowers', 'brainstorming', 'efes-code-map', 'smart-routing', 'starter-check', 'wrap-session')) {
        $agentCopy = Join-Path $fresh ".agents/skills/$name/SKILL.md"
        $claudeCopy = Join-Path $fresh ".claude/skills/$name/SKILL.md"
        Assert-True ((Get-FileHash -LiteralPath $agentCopy).Hash -eq (Get-FileHash -LiteralPath $claudeCopy).Hash) "Skill copies differ for $name."
    }
    $rules = Get-Content -LiteralPath (Join-Path $fresh 'AGENTS.md') -Raw
    Assert-True ($rules -match 'smart-routing' -and $rules -match 'wrap-session') 'A fresh project must explicitly load routing and handoff skills.'
    Assert-True ($rules -notmatch 'gpt-[0-9]') 'Portable project rules must not pin a model generation.'
    $reference = Join-Path $fresh '.claude/skills/using-superpowers/references/antigravity-tools.md'
    Assert-True (Test-Path -LiteralPath $reference) 'A Superpowers bundle lost a reference.'
    $again = & $apply -Path $fresh -Goal 'A new goal must not replace the handoff.'
    Assert-True ($again.Added.Count -eq 0 -and $again.Conflicts.Count -eq 0) 'Repeating setup should be a no-op.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $fresh 'docs/memory/context.md') -Raw) -eq $context) 'Setup replaced the handoff on a repeat run.'
    Write-Output 'PASS new project, both native skill layouts, pending map, and repeat run'

    $existing = (New-Item -ItemType Directory -Path (Join-Path $root 'existing')).FullName
    $ownRule = Join-Path $existing 'AGENTS.md'
    $ownSkill = Join-Path $existing '.agents/skills/ponytail/SKILL.md'
    $ownMemory = Join-Path $existing 'docs/memory/progress.md'
    foreach ($file in @($ownRule, $ownSkill, $ownMemory)) {
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $file))
        [IO.File]::WriteAllText($file, "Project-owned $file")
    }
    $ownRouting = Join-Path $existing '.claude/skills/smart-routing/SKILL.md'
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $ownRouting))
    [IO.File]::WriteAllText($ownRouting, 'Project-defined routing.')
    $before = Get-FileHash -LiteralPath @($ownRule, $ownSkill, $ownMemory, $ownRouting)
    $adopt = & $apply -Path $existing -Goal 'Work on this project.'
    foreach ($item in $before) {
        Assert-True ((Get-FileHash -LiteralPath $item.Path).Hash -eq $item.Hash) "Project content changed at $($item.Path)."
    }
    Assert-True ($adopt.Conflicts -contains '.agents/skills/ponytail') 'Expected the conflicting skill in the summary.'
    Assert-True (Test-Path -LiteralPath (Join-Path $existing '.agents/skills/grilling/SKILL.md')) 'A collision stopped a compatible skill.'
    Assert-True ($adopt.Conflicts -contains '.claude/skills/smart-routing') 'Custom routing must be preserved and reported.'
    Assert-True (Test-Path -LiteralPath (Join-Path $existing '.agents/skills/smart-routing/SKILL.md')) 'Compatible routing was not added.'
    Write-Output 'PASS existing project rules, skill, and handoff preserved'

    $outside = (New-Item -ItemType Directory -Path (Join-Path $root 'outside')).FullName
    $linked = (New-Item -ItemType Directory -Path (Join-Path $root 'linked')).FullName
    $link = Join-Path $linked '.agents'
    $type = if ([IO.Path]::DirectorySeparatorChar -eq '\') { 'Junction' } else { 'SymbolicLink' }
    $null = New-Item -ItemType $type -Path $link -Target $outside
    try {
        $linkResult = & $apply -Path $linked -Goal 'Do not follow links.'
        Assert-True (-not (Get-ChildItem -LiteralPath $outside -Force)) 'Setup wrote through an existing directory link.'
        Assert-True ($linkResult.Conflicts -match '^\.agents/') 'Setup did not report the blocked paths.'
        Assert-True (Test-Path -LiteralPath (Join-Path $linked 'AGENTS.md')) 'A linked directory stopped safe additions.'
    } finally {
        [IO.Directory]::Delete($link)
    }
    Write-Output 'PASS linked directory is preserved and never followed'

    $nestedRoot = (New-Item -ItemType Directory -Path (Join-Path $root 'nested')).FullName
    $partial = Join-Path $nestedRoot '.claude/skills/using-superpowers'
    $null = [IO.Directory]::CreateDirectory($partial)
    $original = Join-Path $source 'skills/superpowers/using-superpowers'
    Copy-Item -LiteralPath (Join-Path $original 'SKILL.md') -Destination $partial
    $referenceLink = Join-Path $partial 'references'
    $null = New-Item -ItemType $type -Path $referenceLink -Target (Join-Path $original 'references')
    try {
        $nested = & $apply -Path $nestedRoot
        Assert-True ($nested.Conflicts -contains '.claude/skills/using-superpowers') 'Setup followed a link inside an existing skill.'
    } finally {
        [IO.Directory]::Delete($referenceLink)
    }
    Write-Output 'PASS nested skill link is preserved and reported'

    $env:PATH = $originalPath
    $withPath = (New-Item -ItemType Directory -Path (Join-Path $root 'normal PATH')).FullName
    $normal = & $apply -Path $withPath
    Assert-True ($normal.Added -contains 'AGENTS.md') 'A normal PATH must not break setup outside a Git repo.'
    Write-Output 'PASS fresh non-Git project with normal PATH'

    if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
        $renamed = (New-Item -ItemType Directory -Path (Join-Path $root 'renamed')).FullName
        & git -C $renamed init -q
        $oldRule = Join-Path $renamed 'AGENTS.md'
        [IO.File]::WriteAllText($oldRule, 'Project rules.')
        & git -C $renamed add -- AGENTS.md
        & git -C $renamed -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'Seed project rules'
        Assert-True ($LASTEXITCODE -eq 0) 'Could not seed the rename fixture.'
        & git -C $renamed mv -- AGENTS.md PROJECT-RULES.md
        Assert-True ($LASTEXITCODE -eq 0) 'Could not stage the rename fixture.'
        $renamedResult = & $apply -Path $renamed
        Assert-True (-not (Test-Path -LiteralPath $oldRule)) 'Setup recreated the original file after a staged rename.'
        Assert-True ($renamedResult.Conflicts -contains 'AGENTS.md') 'The renamed path should be reported as preserved.'
        Assert-True ((Get-Content -LiteralPath (Join-Path $renamed 'PROJECT-RULES.md') -Raw) -eq 'Project rules.') 'Setup changed the renamed file.'
        Write-Output 'PASS staged rename stays intact'
    }

    if ($WithGraphify) {
        $env:PATH = $originalPath
        $broken = (New-Item -ItemType Directory -Path (Join-Path $root 'malformed map')).FullName
        $output = Join-Path $broken 'graphify-out'
        $null = [IO.Directory]::CreateDirectory($output)
        $badGraph = Join-Path $output 'graph.json'
        [IO.File]::WriteAllText($badGraph, '{"nodes":"invalid"}')
        $badHash = (Get-FileHash -LiteralPath $badGraph).Hash
        $badMap = & $apply -Path $broken
        Assert-True ($badMap.Map.Status -eq 'pending') 'Malformed Graphify nodes should leave the map pending.'
        Assert-True ((Get-FileHash -LiteralPath $badGraph).Hash -eq $badHash) 'Setup overwrote an existing malformed map.'
        Write-Output 'PASS malformed existing map preserved and reported pending'
        $mapRoot = (New-Item -ItemType Directory -Path (Join-Path $root 'map')).FullName
        $emptyMap = & $apply -Path $mapRoot
        Assert-True ($emptyMap.Map.Status -eq 'pending') 'A project with only starter files should have a pending map.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $mapRoot 'graphify-out'))) 'An empty build left output that blocks a later attempt.'
        $src = Join-Path $mapRoot 'Routes.cs'
        [IO.File]::WriteAllText($src, 'namespace Demo; public class Routes { public string OldRoute() => "old"; }')
        $firstMap = & $apply -Path $mapRoot
        Assert-True ($firstMap.Map.Status -eq 'ready') "Map should build after adding code: $($firstMap.Map.Reason)"
        [IO.File]::WriteAllText($src, 'namespace Demo; public class Routes { public string OldRoute() => "old"; public string FreshRoute() => "fresh"; }')
        $null = & graphify update $mapRoot
        Assert-True ($LASTEXITCODE -eq 0) 'Graphify refresh failed.'
        $answer = & graphify query FreshRoute --graph (Join-Path $mapRoot 'graphify-out/graph.json') --budget 200
        Assert-True ($LASTEXITCODE -eq 0 -and ($answer -join ' ') -match 'Routes.FreshRoute') 'The refreshed map did not return the new method.'

        $tracked = (New-Item -ItemType Directory -Path (Join-Path $root 'tracked')).FullName
        & git -C $tracked init -q
        $trackedIgnore = Join-Path $tracked '.gitignore'
        [IO.File]::WriteAllText($trackedIgnore, "*.zip`n")
        Copy-Item -LiteralPath $src -Destination $tracked
        $blocked = & $apply -Path $tracked
        Assert-True ($blocked.Map.Status -eq 'pending' -and $blocked.Map.Reason -match 'Git') 'Setup should flag a missing Git exclusion for a generated map.'
        Assert-True ((Get-Content -LiteralPath $trackedIgnore -Raw) -eq "*.zip`n") 'Setup replaced an existing ignore file.'
        Write-Output 'PASS initial map, pending-to-ready retry, refresh, query, and Git output exclusion'

        $deletedRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'deleted')).FullName
        & git -C $deletedRepo init -q
        $deletedRule = Join-Path $deletedRepo 'AGENTS.md'
        [IO.File]::WriteAllText($deletedRule, 'Project rules.')
        & git -C $deletedRepo add -- AGENTS.md
        Remove-Item -LiteralPath $deletedRule
        $afterDeletion = & $apply -Path $deletedRepo
        Assert-True (-not (Test-Path -LiteralPath $deletedRule)) 'Setup restored a locally deleted tracked file.'
        Assert-True ($afterDeletion.Conflicts -contains 'AGENTS.md') 'Setup should report a protected deletion.'
        Write-Output 'PASS locally deleted tracked file stays deleted'
    }
} finally {
    $env:PATH = $originalPath
    $resolved = (Resolve-Path -LiteralPath $root).ProviderPath
    if ($resolved -eq $root -and (Split-Path -Leaf $resolved) -like 'efes-test-*') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
