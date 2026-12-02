param(
    [switch] $WithGraphify,
    [ValidateSet('All', 'Core', 'Design', 'Upgrades', 'Rules', 'Safety', 'Graphify')]
    [string] $Scope = 'All'
)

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
    if ($Scope -in @('All', 'Core', 'Design', 'Upgrades', 'Rules')) {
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
    foreach ($name in @('grilling', 'ponytail', 'using-superpowers', 'brainstorming', 'efes-code-map', 'efficient-codebase-navigation', 'smart-routing', 'starter-check', 'wrap-session')) {
        $agentCopy = Join-Path $fresh ".agents/skills/$name/SKILL.md"
        $claudeCopy = Join-Path $fresh ".claude/skills/$name/SKILL.md"
        Assert-True ((Get-FileHash -LiteralPath $agentCopy).Hash -eq (Get-FileHash -LiteralPath $claudeCopy).Hash) "Skill copies differ for $name."
    }
    $chief = Join-Path $fresh '.agents/skills/design-chief/SKILL.md'
    $chiefClaude = Join-Path $fresh '.claude/skills/design-chief/SKILL.md'
    Assert-True ((Test-Path -LiteralPath $chief -PathType Leaf) -and (Test-Path -LiteralPath $chiefClaude -PathType Leaf)) 'A fresh project must install Design Chief in both native skill layouts.'
    Assert-True ((Get-FileHash -LiteralPath $chief).Hash -eq (Get-FileHash -LiteralPath $chiefClaude).Hash) 'Design Chief must have the same workflow in both layouts.'
    $routingText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/smart-routing/SKILL.md'))
    Assert-True ($routingText -match 'design-chief') 'The default router must send design work to Design Chief.'
    Assert-True ($routingText -match 'newest eligible model generation' -and $routingText -match 'Every delegated assignment requires at least high' -and $routingText -notmatch '\b(?:low|medium) effort\b') 'All delegated assignments must use the newest eligible generation at high effort or higher.'
    $wrapText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/wrap-session/SKILL.md'))
    Assert-True ($wrapText -match 'schema_version' -and $wrapText -match 'docs/memory/checkpoints') 'Fresh wrap-session must define versioned local task checkpoints.'
    $navText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/efficient-codebase-navigation/SKILL.md'))
    Assert-True ($navText -match 'bounded line ranges' -and $navText -match 'stale' -and $navText -match 'node_modules/') 'Fresh efficient-codebase-navigation skill must cover bounded reads, stale fallback, and exclusions.'
    $freshIgnore = [IO.File]::ReadAllText((Join-Path $fresh '.gitignore'))
    Assert-True ($freshIgnore -match '/docs/memory/checkpoints/') 'Fresh .gitignore must exclude local task checkpoints.'
    $rules = Get-Content -LiteralPath (Join-Path $fresh 'AGENTS.md') -Raw
    Assert-True ($rules -match 'smart-routing' -and $rules -match 'wrap-session') 'A fresh project must explicitly load routing and handoff skills.'
    Assert-True ($rules -match 'newest eligible model generation' -and $rules -match 'at least high reasoning effort') 'Fresh project rules must state the worker selection minimum.'
    Assert-True ($rules -notmatch 'gpt-[0-9]') 'Portable project rules must not pin a model generation.'
    $reference = Join-Path $fresh '.claude/skills/using-superpowers/references/antigravity-tools.md'
    Assert-True (Test-Path -LiteralPath $reference) 'A Superpowers bundle lost a reference.'
    $again = & $apply -Path $fresh -Goal 'A new goal must not replace the handoff.'
    Assert-True ($again.Added.Count -eq 0 -and $again.Updated.Count -eq 0 -and $again.Conflicts.Count -eq 0) 'Repeating setup should be a no-op.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $fresh 'docs/memory/context.md') -Raw) -eq $context) 'Setup replaced the handoff on a repeat run.'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $fresh 'docs/process/efes-dev-policy.md'))) 'Downstream projects must not receive EFES-only dev policy.'
    Assert-True ($rules -notmatch 'efes-dev-policy|EFES-only evaluation budget|evaluation-budget') 'Downstream AGENTS.md must not inherit EFES-only evaluation budget.'
    foreach ($layout in @('.agents/skills', '.claude/skills')) {
        foreach ($skillFile in Get-ChildItem -LiteralPath (Join-Path $fresh $layout) -Filter 'SKILL.md' -Recurse -File) {
            $skillContent = [IO.File]::ReadAllText($skillFile.FullName)
            Assert-True ($skillContent -notmatch 'efes-dev-policy|EFES-only evaluation budget') "Downstream skill must not inherit EFES-only dev policy: $($skillFile.FullName)"
        }
    }
    Write-Output 'PASS new project, both native skill layouts, pending map, and repeat run'
    }

    if ($Scope -in @('All', 'Design')) {
    $router = Join-Path $fresh '.agents/skills/smart-routing/design-routes.json'
    Assert-True (Test-Path -LiteralPath $router -PathType Leaf) 'Fresh setup must install the design routing rules.'
    $designRoutes = [IO.File]::ReadAllText($router) | ConvertFrom-Json
    Assert-True ($designRoutes.schemaVersion -eq 1) 'The design role table must identify its schema.'
    $roleNames = @($designRoutes.rules | ForEach-Object role)
    Assert-True (($roleNames -join ',') -ceq 'design-chief,frontend-design,remotion-best-practices,webapp-testing') 'Role order must be stable and each role must occur only once.'
    foreach ($role in $designRoutes.rules) {
        Assert-True (@($role.when).Count -gt 0) "Missing conditions for $($role.role)."
        foreach ($clause in $role.when) {
            Assert-True (@($clause.all).Count -gt 0) "An empty condition would always load $($role.role)."
            Assert-True (-not @($clause.all | Where-Object { $_ -cnotin $designRoutes.facts }).Count) 'A design route uses an unknown task fact.'
        }
    }
    $cases = @(
        @{ Name='UI redesign'; Facts=@('materialUi','runnableWebUi'); Expected='design-chief,frontend-design,webapp-testing' }
        @{ Name='Non-runnable UI redesign'; Facts=@('materialUi'); Expected='design-chief,frontend-design' }
        @{ Name='Video'; Facts=@('video','runnableWebUi'); Expected='remotion-best-practices' }
        @{ Name='Branded motion'; Facts=@('video','brandDirection'); Expected='design-chief,remotion-best-practices' }
        @{ Name='Browser QA'; Facts=@('browserQa','runnableWebUi'); Expected='webapp-testing' }
        @{ Name='Browser tool unavailable'; Facts=@('browserQa'); Expected='webapp-testing' }
        @{ Name='Material UI bug'; Facts=@('browserQa','materialReview'); Expected='design-chief,webapp-testing' }
        @{ Name='Standalone critique'; Facts=@('materialReview'); Expected='design-chief' }
        @{ Name='Small CSS animation'; Facts=@('runnableWebUi'); Expected='' }
        @{ Name='Backend maintenance'; Facts=@(); Expected='' }
        @{ Name='Mixed'; Facts=@('materialUi','video','brandDirection','browserQa','runnableWebUi'); Expected='design-chief,frontend-design,remotion-best-practices,webapp-testing' }
    )
    foreach ($case in $cases) {
        $picked = foreach ($role in $designRoutes.rules) {
            foreach ($clause in $role.when) {
                if (-not @($clause.all | Where-Object { $_ -cnotin $case.Facts }).Count) { $role.role; break }
            }
        }
        Assert-True (($picked -join ',') -ceq $case.Expected) "Unexpected design route for $($case.Name): $($picked -join ',')."
    }
    foreach ($name in $roleNames) {
        $agentSkill = Join-Path $fresh ".agents/skills/$name"
        $claudeSkill = Join-Path $fresh ".claude/skills/$name"
        Assert-True (Test-Path -LiteralPath (Join-Path $agentSkill 'SKILL.md') -PathType Leaf) "Missing native skill $name."
        if ($name -ne 'design-chief') {
            $policy = Join-Path $agentSkill 'agents/openai.yaml'
            Assert-True (Test-Path -LiteralPath $policy -PathType Leaf) "Missing Codex invocation policy for $name."
            Assert-True (([IO.File]::ReadAllText($policy)) -match 'allow_implicit_invocation:\s*false') "$name must load only when selected."
        }
        foreach ($file in Get-ChildItem -LiteralPath $agentSkill -Recurse -File) {
            $suffix = $file.FullName.Substring($agentSkill.Length + 1)
            Assert-True ((Get-FileHash -LiteralPath $file.FullName).Hash -eq (Get-FileHash -LiteralPath (Join-Path $claudeSkill $suffix)).Hash) "Native design bundles differ for $name/$suffix."
        }
    }
    Assert-True ($rules -match 'material UI changes, standalone design review, programmatic video, browser QA') 'Fresh project guidance must activate inline design routing, including standalone review.'
    Write-Output 'PASS design route scope, role exclusions, and native advisor bundles'
    }

    if ($Scope -in @('All', 'Upgrades')) {
    $advisorUpgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'advisor upgrade')).FullName
    foreach ($name in @('smart-routing', 'design-chief', 'frontend-design')) {
        $null = [IO.Directory]::CreateDirectory((Join-Path $advisorUpgrade ".agents/skills/$name"))
    }
    $priorRouter = Join-Path $advisorUpgrade '.agents/skills/smart-routing/SKILL.md'
    $priorChief = Join-Path $advisorUpgrade '.agents/skills/design-chief/SKILL.md'
    $customAdvisor = Join-Path $advisorUpgrade '.agents/skills/frontend-design/SKILL.md'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-advisors.md') -Destination $priorRouter
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/design-chief-before-advisors.md') -Destination $priorChief
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-design-advisors.md') -Destination (Join-Path $advisorUpgrade 'AGENTS.md')
    [IO.File]::WriteAllText($customAdvisor, 'Existing frontend guidance.')
    $advisorUpgradeResult = & $apply -Path $advisorUpgrade
    foreach ($path in @('AGENTS.md', '.agents/skills/smart-routing', '.agents/skills/design-chief')) {
        Assert-True ($advisorUpgradeResult.Updated -contains $path) "The prior known design bundle must update: $path."
    }
    Assert-True (Test-Path -LiteralPath (Join-Path $advisorUpgrade '.agents/skills/smart-routing/design-routes.json') -PathType Leaf) 'The known router upgrade must install its rules.'
    Assert-True (($advisorUpgradeResult.Conflicts -contains '.agents/skills/frontend-design') -and [IO.File]::ReadAllText($customAdvisor) -ceq 'Existing frontend guidance.') 'Preserve an existing customized advisor.'
    Write-Output 'PASS known design guidance upgrades and customized advisor preservation'

    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-quality-first.md') -Destination $priorRouter -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/design-chief-before-quality-first.md') -Destination $priorChief -Force
    $qualityUpgrade = & $apply -Path $advisorUpgrade
    foreach ($name in @('smart-routing', 'design-chief')) {
        $path = ".agents/skills/$name"
        Assert-True ($qualityUpgrade.Updated -contains $path) "Upgrade $name to the current design guidance."
        $actual = (Get-FileHash -LiteralPath (Join-Path $advisorUpgrade "$path/SKILL.md")).Hash
        $expected = (Get-FileHash -LiteralPath (Join-Path $fresh "$path/SKILL.md")).Hash
        Assert-True ($actual -eq $expected) "Upgraded $name must match a fresh install."
    }
    Assert-True (([IO.File]::ReadAllText($customAdvisor)) -ceq 'Existing frontend guidance.') 'Design guidance upgrades must preserve custom advisor content.'
    Write-Output 'PASS quality-first guidance upgrades existing design bundles'

    $blockedMapUpgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'design upgrade without map')).FullName
    foreach ($native in '.agents', '.claude') {
        $reserved = Join-Path $blockedMapUpgrade "$native/skills/efes-code-map"
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $reserved))
        [IO.File]::WriteAllText($reserved, 'Project-owned path')
    }
    $previousRules = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'fixtures/project-rules-before-design-advisors.md'))
    $oldQuery = $previousRules -split '\r?\n' | Where-Object { $_ -like 'At the start of every coding task,*' }
    $previousRules = $previousRules.Replace($oldQuery, '').TrimEnd() + [Environment]::NewLine
    $noMapRules = Join-Path $blockedMapUpgrade 'AGENTS.md'
    [IO.File]::WriteAllText($noMapRules, $previousRules)
    $withoutMap = & $apply -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($withoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'material UI' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade the exact old routing rule without enabling an unavailable map helper.'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-worker-minimum.md') -Destination $noMapRules -Force
    $olderWithoutMap = & $apply -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($olderWithoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'standalone design review' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade any recognized stock rules when map helpers are unavailable.'
    Write-Output 'PASS generated design routing upgrade without an available map helper'

    $upgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'design chief upgrade')).FullName
    $oldRouting = Join-Path $upgrade '.agents/skills/smart-routing/SKILL.md'
    $priorChiefRouting = Join-Path $upgrade '.claude/skills/smart-routing/SKILL.md'
    $ownChief = Join-Path $upgrade '.claude/skills/design-chief/SKILL.md'
    $oldWrap = Join-Path $upgrade '.agents/skills/wrap-session/SKILL.md'
    $ownWrap = Join-Path $upgrade '.claude/skills/wrap-session/SKILL.md'
    $ownNav = Join-Path $upgrade '.claude/skills/efficient-codebase-navigation/SKILL.md'
    foreach ($file in @($oldRouting, $priorChiefRouting, $ownChief, $oldWrap, $ownWrap, $ownNav)) {
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $file))
    }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-design-chief.md') -Destination $oldRouting
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-first-design-chief.md') -Destination $priorChiefRouting
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-worker-minimum.md') -Destination (Join-Path $upgrade 'AGENTS.md')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/wrap-session-before-checkpoints.md') -Destination $oldWrap
    [IO.File]::WriteAllText($ownChief, 'Project-defined design workflow.')
    [IO.File]::WriteAllText($ownWrap, 'Project-defined handoff workflow.')
    [IO.File]::WriteAllText($ownNav, 'Project-defined navigation workflow.')
    $upgraded = & $apply -Path $upgrade
    Assert-True ($upgraded.Updated -contains 'AGENTS.md') 'Restore Graphify startup rules for a recognized starter that previously lacked the query helper.'
    Assert-True ($upgraded.Updated -contains '.agents/skills/smart-routing') 'Update the known previous Smart Routing skill to route design work.'
    Assert-True ($upgraded.Updated -contains '.claude/skills/smart-routing') 'Update the first Design Chief routing skill to use high reasoning or higher for every worker.'
    Assert-True ($upgraded.Updated -contains '.agents/skills/wrap-session') 'Update the known previous wrap-session skill to include task checkpoints.'
    $currentRoutingHash = (Get-FileHash -LiteralPath (Join-Path $fresh '.agents/skills/smart-routing/SKILL.md')).Hash
    foreach ($file in @($oldRouting, $priorChiefRouting)) {
        Assert-True ((Get-FileHash -LiteralPath $file).Hash -eq $currentRoutingHash) 'The upgraded router must match a fresh install.'
    }
    $currentWrapHash = (Get-FileHash -LiteralPath (Join-Path $fresh '.agents/skills/wrap-session/SKILL.md')).Hash
    Assert-True ((Get-FileHash -LiteralPath $oldWrap).Hash -eq $currentWrapHash) 'The upgraded wrap-session skill must match a fresh install.'
    Assert-True ($upgraded.Added -contains '.agents/skills/design-chief') 'Upgrade must add the new skill to the compatible layout.'
    Assert-True ($upgraded.Added -contains '.agents/skills/efficient-codebase-navigation') 'Upgrade must add efficient-codebase-navigation to the compatible layout.'
    Assert-True (($upgraded.Conflicts -contains '.claude/skills/design-chief') -and [IO.File]::ReadAllText($ownChief) -ceq 'Project-defined design workflow.') 'Upgrade must report a custom Design Chief and preserve its content.'
    Assert-True (($upgraded.Conflicts -contains '.claude/skills/wrap-session') -and [IO.File]::ReadAllText($ownWrap) -ceq 'Project-defined handoff workflow.') 'Upgrade must report a custom wrap-session and preserve its content.'
    Assert-True (($upgraded.Conflicts -contains '.claude/skills/efficient-codebase-navigation') -and [IO.File]::ReadAllText($ownNav) -ceq 'Project-defined navigation workflow.') 'Upgrade must report a custom navigation skill and preserve its content.'
    Write-Output 'PASS Design Chief, navigation, and wrap-session upgrade preserves customized workflows'
    }

    if ($Scope -in @('All', 'Rules')) {
    Assert-True ($first.Graphify.Status -eq 'missing') 'Report a missing CLI separately from the map.'
    Assert-True ($rules -match 'start of every coding task' -and $rules -match 'efes-code-map/Query-CodeMap\.ps1') 'A fresh project must query Graphify first.'
    Assert-True ($rules -match 'If the client denies the query, use targeted search for the rest of that session') 'Avoid repeating a denied query in the same session.'
    Assert-True ($rules -match 'Read `docs/memory/decisions\.md` when a decision affects the task') 'A fresh project must load decision history on demand.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $fresh 'CLAUDE.md') -Raw).Trim() -eq '@AGENTS.md') 'Claude should import the shared rule.'
    Assert-True (Test-Path -LiteralPath (Join-Path $fresh '.agents/skills/efes-code-map/Query-CodeMap.ps1')) 'The code-map command must ship with the skill.'

    $compatible = (New-Item -ItemType Directory -Path (Join-Path $root 'compatible rules')).FullName
    $customAgent = Join-Path $compatible 'AGENTS.md'
    $customClaude = Join-Path $compatible 'CLAUDE.md'
    $originalRules = "# Project rules"+[Environment]::NewLine+"Use the project tests."
    [IO.File]::WriteAllText($customAgent, $originalRules)
    [IO.File]::WriteAllText($customClaude, 'Use the release checklist.')
    $adoptedRules = & $apply -Path $compatible -AdoptRules AGENTS.md,CLAUDE.md
    Assert-True ($adoptedRules.Updated.Count -eq 2) 'Compatible rules should be updated.'
    $agentText = [IO.File]::ReadAllText($customAgent)
    $claudeText = [IO.File]::ReadAllText($customClaude)
    Assert-True ($agentText.StartsWith($originalRules) -and $agentText -match 'start of every coding task') 'Adoption did not preserve and extend AGENTS.md.'
    Assert-True ($claudeText.StartsWith('Use the release checklist.') -and $claudeText -match '@AGENTS\.md') 'Adoption did not preserve and extend CLAUDE.md.'
    $repeatRules = & $apply -Path $compatible -AdoptRules AGENTS.md,CLAUDE.md
    Assert-True ($repeatRules.Updated.Count -eq 0 -and [IO.File]::ReadAllText($customAgent) -ceq $agentText) 'Rule adoption should be idempotent.'
    [IO.File]::WriteAllText($customAgent, 'Never use Graphify for discovery.')
    $clash = & $apply -Path $compatible -AdoptRules AGENTS.md
    Assert-True ($clash.Conflicts -contains 'AGENTS.md' -and [IO.File]::ReadAllText($customAgent) -ceq 'Never use Graphify for discovery.') 'A conflicting Graphify rule must be preserved.'
    Write-Output 'PASS compatible rule adoption, repeat apply, and conflicting rule'

    $retrySkill = Join-Path $fresh '.agents/skills/grilling/SKILL.md'
    $skillBody = [IO.File]::ReadAllText($retrySkill)
    $lf = $skillBody -replace '\r\n', [char] 10
    $otherEnding = if ($skillBody -ceq $lf) { $lf.Replace([string] [char] 10, ([string] [char] 13 + [char] 10)) } else { $lf }
    [IO.File]::WriteAllText($retrySkill, $otherEnding)
    $equivalentImport = Join-Path $fresh 'CLAUDE.md'
    [IO.File]::WriteAllText($equivalentImport, '@./AGENTS.md')
    $equivalent = & $apply -Path $fresh
    Assert-True ($equivalent.Preserved -contains '.agents/skills/grilling') 'Line endings must not make an identical Markdown skill conflict.'
    Assert-True ($equivalent.Preserved -contains 'CLAUDE.md' -and [IO.File]::ReadAllText($equivalentImport) -ceq '@./AGENTS.md') 'Keep an equivalent native import.'
    Write-Output 'PASS equivalent Linux and Windows skill text and Claude import'

    $blockedSkills = (New-Item -ItemType Directory -Path (Join-Path $root 'blocked query rule')).FullName
    $blockedRules = Join-Path $blockedSkills 'AGENTS.md'
    [IO.File]::WriteAllText($blockedRules, 'Keep the project tests green.')
    foreach ($native in '.agents', '.claude') { [IO.File]::WriteAllText((Join-Path $blockedSkills $native), 'Project-owned path') }
    $noQuery = & $apply -Path $blockedSkills -AdoptRules AGENTS.md
    Assert-True ($noQuery.Conflicts -like '*/efes-code-map') 'Report the unavailable query bundles.'
    Assert-True ([IO.File]::ReadAllText($blockedRules) -ceq 'Keep the project tests green.') 'Avoid adding a rule whose helper cannot run.'
    foreach ($native in '.agents', '.claude') { [IO.File]::Delete((Join-Path $blockedSkills $native)) }
    $recovered = & $apply -Path $blockedSkills -AdoptRules AGENTS.md
    Assert-True ($recovered.Updated -contains 'AGENTS.md') 'Activate the graph rule when the bundle becomes available.'
    Write-Output 'PASS query rule waits for a native helper and reapply recovers'
    }


    if ($Scope -in @('All', 'Safety')) {
    if ([IO.Path]::DirectorySeparatorChar -eq '\') {
        $managerDir = Join-Path $root 'mock manager'
        $installRoot = Join-Path $root 'install flow'
        $null = [IO.Directory]::CreateDirectory($managerDir)
        $null = [IO.Directory]::CreateDirectory($installRoot)
        $env:PATH = $managerDir
        # A local fixture exercises consent without downloading a package.
        $manager = Join-Path $managerDir 'uv.cmd'
        [IO.File]::WriteAllLines($manager, @(
            '@echo off',
            'if "%*"=="tool dir --bin" exit /b 1',
            'if not "%*"=="tool install graphifyy" exit /b 2',
            'echo called>"%~dp0attempt.txt"',
            'exit /b 3'
        ))
        $declined = & $apply -Path $installRoot
        Assert-True ($declined.Graphify.Status -eq 'missing' -and -not (Test-Path -LiteralPath (Join-Path $managerDir 'attempt.txt'))) 'Setup installed a package without consent.'
        $failed = & $apply -Path $installRoot -InstallGraphify
        Assert-True ($failed.Graphify.Status -eq 'failed' -and $failed.Map.Status -eq 'pending') 'Installer failure must leave the map pending.'
        Assert-True (Test-Path -LiteralPath (Join-Path $managerDir 'attempt.txt')) 'Setup did not invoke the supported manager.'
        [IO.File]::WriteAllLines((Join-Path $managerDir 'stub.txt'), @('@echo off', 'echo graphify 0.9.120', 'exit /b 0'))
        [IO.File]::WriteAllLines($manager, @(
            '@echo off',
            'if "%*"=="tool dir --bin" exit /b 1',
            'if not "%*"=="tool install graphifyy" exit /b 2',
            'copy /Y "%~dp0stub.txt" "%~dp0graphify.cmd" >nul',
            'exit /b %errorlevel%'
        ))
        $installed = & $apply -Path $installRoot -InstallGraphify
        Assert-True ($installed.Graphify.Status -eq 'installed' -and $installed.Graphify.Executable -like '*graphify.cmd') 'Verify an accepted CLI install before building the map.'
        Assert-True ($installed.Map.Status -eq 'pending') 'A verified CLI and empty map must have separate statuses.'
        $checked = & $apply -Path $installRoot -InstallGraphify
        Assert-True ($checked.Graphify.Status -eq 'available') 'Setup should reuse the installed CLI.'

        $fakeOutput = Join-Path $installRoot 'graphify-out'
        $null = [IO.Directory]::CreateDirectory($fakeOutput)
        [IO.File]::WriteAllText((Join-Path $fakeOutput 'graph.json'), '{"nodes":[{"id":"Demo"}]}')
        $incomplete = & $apply -Path $installRoot
        Assert-True ($incomplete.Map.Status -eq 'pending') 'An index without a manifest and root marker cannot be used.'
        $fakeOutside = Join-Path $root 'query-outside'
        $null = [IO.Directory]::CreateDirectory($fakeOutside)
        [IO.File]::WriteAllText((Join-Path $fakeOutside 'Example.ps1'), 'Write-Output "examples"')
        $sourceLink = Join-Path $installRoot 'linked-source'
        $null = New-Item -ItemType Junction -Path $sourceLink -Target $fakeOutside
        try {
            [IO.File]::WriteAllText((Join-Path $fakeOutput 'manifest.json'), '{"linked-source/Example.ps1":{"mtime":0}}')
            [IO.File]::WriteAllText((Join-Path $fakeOutput '.graphify_root'), '.')
            [IO.File]::SetLastWriteTimeUtc((Join-Path $fakeOutput 'graph.json'), [DateTime]::UtcNow.AddSeconds(1))
            [IO.File]::WriteAllLines((Join-Path $managerDir 'graphify.cmd'), @('@echo off', 'echo NODE Example [src=linked-source/Example.ps1 loc=L1 community=1]', 'exit /b 0'))
            $query = Join-Path $installRoot '.agents/skills/efes-code-map/Query-CodeMap.ps1'
            $linkedQuery = & $query -Path $installRoot -Query Example
            Assert-True ($LASTEXITCODE -ne 0 -and $linkedQuery -notmatch 'linked-source') 'The query must reject references behind an external junction.'
        } finally {
            [IO.Directory]::Delete($sourceLink)
        }
        $plainSource = Join-Path $installRoot 'Example.ps1'
        [IO.File]::WriteAllText($plainSource, 'Write-Output "local example"')
        [IO.File]::WriteAllText((Join-Path $fakeOutput 'manifest.json'), '{"Example.ps1":{"mtime":0}}')
        [IO.File]::WriteAllText((Join-Path $fakeOutput 'graph.json'), '{"nodes":[null]}')
        $junk = & $apply -Path $installRoot
        Assert-True ($junk.Map.Status -eq 'pending') 'An empty node cannot make a map ready.'
        [IO.File]::WriteAllText((Join-Path $fakeOutput 'graph.json'), '{"nodes":[{"id":"Example"}]}')
        $longSymbol = 'A' * 270
        [IO.File]::WriteAllLines((Join-Path $managerDir 'graphify.cmd'), @(
            '@echo off',
            "echo NODE $longSymbol [src=Example.ps1 loc=L1 community=1]",
            'echo NODE Example [src=Example.ps1 loc=L1 community=1]',
            'exit /b 0'
        ))
        $shortAnswer = & $query -Path $installRoot -Query Example -Budget 80
        Assert-True ($LASTEXITCODE -eq 0 -and $shortAnswer -ceq 'Example.ps1:1 Example') 'Only emit complete references within the text budget.'
        Write-Output 'PASS incomplete maps, linked sources, and bounded whole references'

        $env:PATH = $managerDir
        $offPath = Join-Path $managerDir 'bin'
        $null = [IO.Directory]::CreateDirectory($offPath)
        $resolvedPath = Join-Path $offPath 'graphify.exe'
        [IO.File]::WriteAllText($resolvedPath, 'Resolver fixture')
        [IO.File]::Delete((Join-Path $managerDir 'graphify.cmd'))
        [IO.File]::WriteAllLines($manager, @('@echo off', 'echo %~dp0bin', 'exit /b 0'))
        . (Join-Path $source 'skills/efes-code-map/GraphifyCli.ps1')
        $global:LASTEXITCODE = 42
        Assert-True ((Get-EfesGraphify) -eq $resolvedPath) 'Resolve an off-PATH CLI in the current shell after a nonzero command exit.'
        $env:PATH = ''
        $unavailable = & $apply -Path $installRoot -InstallGraphify
        Assert-True ($unavailable.Graphify.Status -eq 'unavailable' -and $unavailable.Map.Status -eq 'pending') 'Setup should handle a missing package manager.'
        Write-Output 'PASS declined, failed, accepted and unavailable Graphify install'
    }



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

        $cpRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'checkpoints')).FullName
        & git -C $cpRepo init -q
        $null = & $apply -Path $cpRepo -Goal 'Verify local checkpoint ignore and revision staleness.'
        & git -C $cpRepo check-ignore --quiet -- docs/memory/checkpoints/sample.md
        Assert-True ($LASTEXITCODE -eq 0) 'Fresh project .gitignore must exclude local checkpoints from Git.'
        [IO.File]::WriteAllText((Join-Path $cpRepo 'app.txt'), 'v1')
        & git -C $cpRepo add -- app.txt .gitignore
        & git -C $cpRepo -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'Commit v1'
        $rev1 = (& git -C $cpRepo rev-parse --short HEAD).Trim()
        $cpDir = Join-Path $cpRepo 'docs/memory/checkpoints'
        $null = [IO.Directory]::CreateDirectory($cpDir)
        $cpFile = Join-Path $cpDir 'sample.md'
        [IO.File]::WriteAllText($cpFile, "---`nschema_version: 1`ntask: sample`nrevision: $rev1`n---`n# Task checkpoint`n")
        $statusText = (& git -C $cpRepo status --short -- docs/memory/checkpoints/) -join ''
        Assert-True ([string]::IsNullOrEmpty($statusText)) 'Local checkpoint must stay untracked by Git status.'
        [IO.File]::WriteAllText((Join-Path $cpRepo 'app.txt'), 'v2')
        & git -C $cpRepo add -- app.txt
        & git -C $cpRepo -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'Commit v2'
        $rev2 = (& git -C $cpRepo rev-parse --short HEAD).Trim()
        Assert-True ($rev1 -ne $rev2) 'Advancing HEAD must make the recorded checkpoint revision detectable as stale.'
        Write-Output 'PASS local checkpoints are gitignored and revision drift is detectable'

        Assert-True (-not (Test-Path -LiteralPath (Join-Path $renamed 'CLAUDE.md'))) 'Avoid creating an import whose shared file was renamed.'

        $guarded = (New-Item -ItemType Directory -Path (Join-Path $root 'deleted reserved paths')).FullName
        & git -C $guarded init -q
        $singleSkill = Join-Path $guarded '.agents/skills/efes-code-map'
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $singleSkill))
        [IO.File]::WriteAllText($singleSkill, 'Previous tracked file.')
        $oldDocs = Join-Path $guarded 'docs'
        [IO.File]::WriteAllText($oldDocs, 'Previous tracked file.')
        & git -C $guarded add -- .
        Assert-True ($LASTEXITCODE -eq 0) 'Could not seed deleted-path fixtures.'
        [IO.File]::Delete($singleSkill)
        [IO.File]::Delete($oldDocs)
        $regular = & $apply -Path $guarded
        Assert-True (-not (Test-Path -LiteralPath $singleSkill) -and -not (Test-Path -LiteralPath $oldDocs)) 'Preserve deleted tracked paths even when setup wants to create directories there.'
        Assert-True ($regular.Conflicts -contains '.agents/skills/efes-code-map') 'Report the deleted skill path.'
        Write-Output 'PASS deleted tracked parent and exact skill paths stay absent'

        $corrupt = (New-Item -ItemType Directory -Path (Join-Path $root 'unreadable index')).FullName
        & git -C $corrupt init -q
        [IO.File]::WriteAllText((Join-Path $corrupt '.git/index'), 'bad index')
        $blockedGit = $false
        try { $null = & $apply -Path $corrupt } catch { $blockedGit = $_.Exception.Message -match 'Git.+(state|index)' }
        Assert-True ($blockedGit -and -not (Test-Path -LiteralPath (Join-Path $corrupt 'AGENTS.md'))) 'A failed Git state check must stop setup before it writes.'
        # GitHub Actions pwsh dot-sources scripts and exits with any lingering $LASTEXITCODE.
        $global:LASTEXITCODE = 0
        Write-Output 'PASS corrupt Git index blocks setup before writes'

    }
    }

    if ($WithGraphify -or $Scope -eq 'Graphify') {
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

        $queryHelper = Join-Path $mapRoot '.agents/skills/efes-code-map/Query-CodeMap.ps1'
        $knownAnswer = & $queryHelper -Path $mapRoot -Query 'FreshRoute'
        Assert-True ($LASTEXITCODE -eq 0 -and ($knownAnswer -join ' ') -match 'Routes.cs:\d+.*FreshRoute') 'The bundled query must return source references for the requested symbol.'

        $guidance = Join-Path $mapRoot 'AGENTS.md'
        $guidanceTime = [IO.File]::GetLastWriteTimeUtc($guidance)
        try {
            [IO.File]::SetLastWriteTimeUtc($guidance, [DateTime]::UtcNow.AddMinutes(1))
            $docsAnswer = & $queryHelper -Path $mapRoot -Query 'FreshRoute'
            Assert-True ($LASTEXITCODE -eq 0 -and $docsAnswer -match 'FreshRoute') 'A Markdown-only change must not make the code graph stale.'
        } finally {
            [IO.File]::SetLastWriteTimeUtc($guidance, $guidanceTime)
        }
        $sourceTime = [IO.File]::GetLastWriteTimeUtc($src)
        try {
            [IO.File]::SetLastWriteTimeUtc($src, [DateTime]::UtcNow.AddMinutes(1))
            $staleAnswer = & $queryHelper -Path $mapRoot -Query 'FreshRoute'
            Assert-True ($LASTEXITCODE -ne 0 -and $staleAnswer -match 'stale') 'A graph should reject a changed indexed file.'
        } finally {
            [IO.File]::SetLastWriteTimeUtc($src, $sourceTime)
        }

        $missingAnswer = & $queryHelper -Path $broken -Query 'FreshRoute'
        Assert-True ($LASTEXITCODE -ne 0 -and $missingAnswer -match 'targeted source search') 'An unusable graph must fall back to targeted search.'
        $missingGraphDir = if ($existing) { $existing } else { (New-Item -ItemType Directory -Path (Join-Path $root 'pending-map')).FullName }
        $pendingAnswer = & $queryHelper -Path $missingGraphDir -Query 'FreshRoute'
        Assert-True ($LASTEXITCODE -ne 0 -and $pendingAnswer -match 'targeted source search') 'A missing graph must fall back to targeted search.'
        Write-Output 'PASS bounded source references and query fallback'


        $tracked = (New-Item -ItemType Directory -Path (Join-Path $root 'tracked')).FullName
        & git -C $tracked init -q
        $trackedIgnore = Join-Path $tracked '.gitignore'
        [IO.File]::WriteAllText($trackedIgnore, "*.zip`n")
        Copy-Item -LiteralPath $src -Destination $tracked
        $blocked = & $apply -Path $tracked
        Assert-True ($blocked.Map.Status -eq 'pending' -and $blocked.Map.Reason -match 'Git') 'Setup should flag a missing Git exclusion for a generated map.'
        Assert-True ((Get-Content -LiteralPath $trackedIgnore -Raw) -eq "*.zip`n") 'Setup replaced an existing ignore file.'

        [IO.File]::AppendAllText($trackedIgnore, '/graphify-out/' + [Environment]::NewLine)
        $trackedOutput = Join-Path $tracked 'graphify-out'
        $null = [IO.Directory]::CreateDirectory($trackedOutput)
        $trackedGraph = Join-Path $trackedOutput 'graph.json'
        Copy-Item -LiteralPath (Join-Path $mapRoot 'graphify-out/graph.json') -Destination $trackedGraph
        & git -C $tracked add -f -- graphify-out/graph.json
        Assert-True ($LASTEXITCODE -eq 0) 'Could not seed a tracked graph.'
        $trackedResult = & $apply -Path $tracked
        Assert-True ($trackedResult.Map.Status -eq 'pending' -and $trackedResult.Map.Reason -match 'tracked') 'A force-added graph must stay pending even if the folder is ignored.'
        Write-Output 'PASS initial map, pending-to-ready retry, refresh, query, and Git output protection'

        $deletedRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'deleted')).FullName
        & git -C $deletedRepo init -q
        $deletedRule = Join-Path $deletedRepo 'AGENTS.md'
        [IO.File]::WriteAllText($deletedRule, 'Project rules.')
        & git -C $deletedRepo add -- AGENTS.md
        Remove-Item -LiteralPath $deletedRule
        $oldOutput = Join-Path $deletedRepo 'graphify-out'
        [IO.File]::WriteAllText($oldOutput, 'Previous tracked output file.')
        & git -C $deletedRepo add -- graphify-out
        Assert-True ($LASTEXITCODE -eq 0) 'Could not seed the old output path.'
        [IO.File]::Delete($oldOutput)
        Copy-Item -LiteralPath $src -Destination $deletedRepo
        $afterDeletion = & $apply -Path $deletedRepo
        Assert-True (-not (Test-Path -LiteralPath $oldOutput) -and $afterDeletion.Map.Reason -match 'tracked') 'The exact deleted graph output path must stay absent.'
        Assert-True (-not (Test-Path -LiteralPath $deletedRule)) 'Setup restored a locally deleted tracked file.'
        Assert-True ($afterDeletion.Conflicts -contains 'AGENTS.md') 'Setup should report a protected deletion.'
        Write-Output 'PASS locally deleted tracked file stays deleted'
    }
    $global:LASTEXITCODE = 0
} finally {
    $env:PATH = $originalPath
    $resolved = (Resolve-Path -LiteralPath $root).ProviderPath
    if ($resolved -eq $root -and (Split-Path -Leaf $resolved) -like 'efes-test-*') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
