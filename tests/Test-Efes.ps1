param(
    [switch] $WithEfesMap,
    [ValidateSet('All', 'Core', 'Bootstrap', 'BootstrapRegression', 'Design', 'Founder', 'Update', 'Upgrades', 'Rules', 'Safety', 'EfesMap')]
    [string] $Scope = 'All'
)

$ErrorActionPreference = 'Stop'
if ($Scope -eq 'BootstrapRegression' -and [IO.Path]::DirectorySeparatorChar -ne '\') {
    throw 'The bootstrap regression gate requires Windows.'
}
$source = Split-Path -Parent $PSScriptRoot
$apply = Join-Path $source 'scripts/Apply-Efes.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('efes-test-' + [Guid]::NewGuid().ToString('N'))
$fixtureTemp = [IO.Directory]::CreateDirectory((Join-Path $root 'temp')).FullName
$originalPath = $env:PATH
$originalTemp = $env:TEMP
$originalTmp = $env:TMP

function Assert-True($Condition, $Message) {
    if (-not $Condition) { throw $Message }
}

try {
    $env:TEMP = $fixtureTemp
    $env:TMP = $fixtureTemp
    $env:PATH = ''
    if ($Scope -in @('All', 'Core', 'Design', 'Founder', 'Upgrades', 'Rules')) {
    $fresh = (New-Item -ItemType Directory -Path (Join-Path $root 'new project')).FullName
    $first = & $apply -Profile Full -Path $fresh -Goal 'Plot a CSV with spaces.'
    Assert-True ($first.Map.Status -eq 'pending') 'Missing efesmap should leave the map pending.'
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
    $selection = [regex]::Match($routingText, '(?ms)^## Project skill selection\r?\n(.+?)^## Design and validation').Groups[1].Value
    Assert-True ($selection -match 'Head Ant owns selection' -and $selection -match 'native discovery or local frontmatter' -and
        $selection -match 'docs/memory/context.md' -and $selection -match 'Reuse it on resume' -and
        $selection -match 'task may need a skill outside the list' -and
        $selection -match '\*\*Required\*\*' -and $selection -match '\*\*On demand\*\*' -and $selection -match '\*\*Skipped\*\*' -and
        $selection -match 'excludedComponents.*policyExcludedComponents') 'The installed policy must distinguish required guidance from task-selected bodies and honor existing exclusions.'
    Assert-True ($routingText -match 'verify material claims' -and $routingText -match 'authorized context') 'Retain evidence and privacy safeguards.'


    Assert-True ($routingText -match 'design-chief') 'The default router must send design work to Design Chief.'



    & (Join-Path $PSScriptRoot 'Test-SmartOffice.ps1') -Project $fresh
    $wrapText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/wrap-session/SKILL.md'))
    Assert-True ($wrapText -match 'schema_version' -and $wrapText -match 'docs/memory/checkpoints') 'Fresh wrap-session must define versioned local task checkpoints.'
    $navText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/efficient-codebase-navigation/SKILL.md'))
    Assert-True ($navText -match 'bounded line ranges' -and $navText -match 'stale' -and $navText -match 'node_modules/') 'Fresh efficient-codebase-navigation skill must cover bounded reads, stale fallback, and exclusions.'
    $freshIgnore = [IO.File]::ReadAllText((Join-Path $fresh '.gitignore'))
    Assert-True ($freshIgnore -match '/docs/memory/checkpoints/') 'Fresh .gitignore must exclude local task checkpoints.'
    Assert-True ($freshIgnore -match '/\.efesmap/') 'Fresh .gitignore must exclude local efesmap cache.'
    $rules = Get-Content -LiteralPath (Join-Path $fresh 'AGENTS.md') -Raw
    Assert-True ($rules -match 'smart-routing' -and $rules -match 'wrap-session') 'A fresh project must explicitly load routing and handoff skills.'
    Assert-True ($rules -match 'Head Ant' -and $rules -match 'decides whether delegation helps' -and $rules -notmatch 'Smart Office Intake') 'The main agent must choose the workflow.'
    Assert-True ($rules -notmatch 'gpt-[0-9]') 'Portable project rules must not pin a model generation.'
    $reference = Join-Path $fresh '.claude/skills/using-superpowers/references/antigravity-tools.md'
    Assert-True (Test-Path -LiteralPath $reference) 'A Superpowers bundle lost a reference.'
    $contextWithShortlist = $context + "`n## Optional skills`n`n- webapp-testing if a browser interface is added.`n"
    [IO.File]::WriteAllText((Join-Path $fresh 'docs/memory/context.md'), $contextWithShortlist)
    $again = & $apply -Profile Full -Path $fresh -Goal 'A new goal must not replace the handoff.'
    Assert-True ($again.Added.Count -eq 0 -and $again.Updated.Count -eq 0 -and $again.Conflicts.Count -eq 0) 'Repeating setup should be a no-op.'
    Assert-True (([IO.File]::ReadAllText((Join-Path $fresh 'docs/memory/context.md'))) -ceq $contextWithShortlist) 'Setup must preserve the handoff and its shortlist on a repeat run.'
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

    if ($Scope -in @('All', 'Founder')) {
    $freshProfilePath = Join-Path $fresh 'docs/memory/project.json'
    Assert-True (Test-Path -LiteralPath $freshProfilePath -PathType Leaf) 'Fresh setup must create docs/memory/project.json.'
    $freshProfile = [IO.File]::ReadAllText($freshProfilePath) | ConvertFrom-Json
    Assert-True ($freshProfile.schemaVersion -eq 1 -and $freshProfile.intent -eq 'unknown' -and $null -eq $freshProfile.founder.enabled) 'Fresh project profile must default to unknown intent with Founder off by default.'

    $efesProfilePath = Join-Path $source 'docs/memory/project.json'
    Assert-True (Test-Path -LiteralPath $efesProfilePath -PathType Leaf) 'EFES checkout must declare its own docs/memory/project.json.'
    $efesProfile = [IO.File]::ReadAllText($efesProfilePath) | ConvertFrom-Json
    Assert-True ($efesProfile.intent -eq 'personal_internal' -and $efesProfile.founder.enabled -eq $false) 'EFES itself must disable automatic Founder activation.'

    $founderAgent = Join-Path $fresh '.agents/skills/founder'
    $founderClaude = Join-Path $fresh '.claude/skills/founder'
    foreach ($rel in @('SKILL.md', 'agents/openai.yaml', 'references/marketing.md', 'references/synthetic-users.md', 'references/b2b-engineering.md', 'references/b2c-consumer.md')) {
        $left = Join-Path $founderAgent $rel
        $right = Join-Path $founderClaude $rel
        Assert-True ((Test-Path -LiteralPath $left -PathType Leaf) -and (Test-Path -LiteralPath $right -PathType Leaf)) "Missing Founder bundle file $rel."
        Assert-True ((Get-FileHash -LiteralPath $left).Hash -eq (Get-FileHash -LiteralPath $right).Hash) "Founder bundle differs across native layouts for $rel."
    }
    $founderPolicy = [IO.File]::ReadAllText((Join-Path $founderAgent 'agents/openai.yaml'))
    Assert-True ($founderPolicy -match 'allow_implicit_invocation:\s*false') 'Founder skill must stay explicit-only in Codex.'
    $founderSkillText = [IO.File]::ReadAllText((Join-Path $founderAgent 'SKILL.md'))
    Assert-True ($founderSkillText -match '\[Observed\]' -and $founderSkillText -match '\[Simulated\]' -and $founderSkillText -match 'Must-fix' -and $founderSkillText -match 'Linked Big Goal') 'Founder skill must enforce Observed vs Simulated separation and prioritized feedback fields.'

    $founderRouterPath = Join-Path $fresh '.agents/skills/smart-routing/founder-routes.json'
    Assert-True (Test-Path -LiteralPath $founderRouterPath -PathType Leaf) 'Fresh setup must install founder-routes.json.'
    $founderRoutesRaw = [IO.File]::ReadAllText($founderRouterPath)
    Assert-True ($founderRoutesRaw -notmatch 'efes-dev-policy|EFES-only evaluation budget') 'Downstream founder-routes.json must not reference EFES-only dev policy.'
    $founderRoutes = $founderRoutesRaw | ConvertFrom-Json
    Assert-True ($founderRoutes.schemaVersion -eq 1 -and $founderRoutes.projectConfigPath -eq 'docs/memory/project.json') 'founder-routes.json must declare schemaVersion 1 and projectConfigPath.'
    foreach ($rule in $founderRoutes.rules) {
        Assert-True (@($rule.when).Count -gt 0) "Missing conditions for $($rule.role)."
        foreach ($clause in $rule.when) {
            Assert-True (-not @($clause.all | Where-Object { $_ -cnotin $founderRoutes.facts }).Count) 'A Founder route uses an unknown fact.'
        }
    }

    function Resolve-FounderRoute($ProfileObj, [string[]] $TaskFacts) {
        $isEligible = ($ProfileObj.intent -cin $founderRoutes.eligibleIntents) -and ($ProfileObj.founder.enabled -ne $false)
        $facts = [System.Collections.Generic.List[string]]::new()
        if ($isEligible) { $facts.Add('eligibleProject') }
        if ($ProfileObj.founder.enabled -eq $false) { $facts.Add('explicitOptOut') }
        foreach ($f in $TaskFacts) { if ($f) { $facts.Add($f) } }
        $selectedRoles = @()
        foreach ($rule in $founderRoutes.rules) {
            $excluded = @($rule.unless | Where-Object { $_ -cin $facts }).Count -gt 0
            if ($excluded) { continue }
            foreach ($clause in $rule.when) {
                if (-not @($clause.all | Where-Object { $_ -cnotin $facts }).Count) { $selectedRoles += $rule.role; break }
            }
        }
        $selectedModules = @()
        if ($selectedRoles -contains 'founder') {
            foreach ($mod in $founderRoutes.modules) {
                foreach ($clause in $mod.when) {
                    if (-not @($clause.all | Where-Object { $_ -cnotin $facts }).Count) { $selectedModules += $mod.path; break }
                }
            }
        }
        [pscustomobject]@{ Roles = ($selectedRoles -join ','); Modules = ($selectedModules -join ',') }
    }

    $cmmProfile = [pscustomobject]@{ intent = 'commercial_product'; founder = [pscustomobject]@{ enabled = $null } }
    $ekiptvProfile = [pscustomobject]@{ intent = 'external_user_product'; founder = [pscustomobject]@{ enabled = $null } }
    $unknownProfile = [pscustomobject]@{ intent = 'unknown'; founder = [pscustomobject]@{ enabled = $null } }
    $optOutCommercial = [pscustomobject]@{ intent = 'commercial_product'; founder = [pscustomobject]@{ enabled = $false } }

    $founderCases = @(
        @{ Name='CMM positioning'; Profile=$cmmProfile; Facts=@('positioningMarketing','b2bEngineering'); Roles='founder'; Modules='references/marketing.md,references/b2b-engineering.md' }
        @{ Name='CMM synthetic review'; Profile=$cmmProfile; Facts=@('syntheticUserResearch','b2bEngineering','runnableTarget'); Roles='founder'; Modules='references/synthetic-users.md,references/b2b-engineering.md' }
        @{ Name='EKIptv onboarding research'; Profile=$ekiptvProfile; Facts=@('syntheticUserResearch','b2cConsumer','runnableTarget'); Roles='founder'; Modules='references/synthetic-users.md,references/b2c-consumer.md' }
        @{ Name='EKIptv unavailable runtime'; Profile=$ekiptvProfile; Facts=@('productMilestoneReview','b2cConsumer'); Roles='founder'; Modules='references/synthetic-users.md,references/b2c-consumer.md' }
        @{ Name='EFES personal marketing'; Profile=$efesProfile; Facts=@('positioningMarketing'); Roles=''; Modules='' }
        @{ Name='Unknown default strategy'; Profile=$unknownProfile; Facts=@('productStrategy'); Roles=''; Modules='' }
        @{ Name='CMM routine bugfix'; Profile=$cmmProfile; Facts=@('routineMaintenance','productStrategy','b2bEngineering'); Roles=''; Modules='' }
        @{ Name='Commercial config opt-out'; Profile=$optOutCommercial; Facts=@('positioningMarketing','b2bEngineering'); Roles=''; Modules='' }
        @{ Name='Commercial task opt-out'; Profile=$cmmProfile; Facts=@('explicitOptOut','positioningMarketing'); Roles=''; Modules='' }
        @{ Name='Personal explicit opt-in'; Profile=$efesProfile; Facts=@('explicitOptIn','productStrategy'); Roles=''; Modules='' }
        @{ Name='Unknown explicit opt-in'; Profile=$unknownProfile; Facts=@('explicitOptIn','productStrategy'); Roles='founder'; Modules='references/marketing.md' }
    )
    foreach ($case in $founderCases) {
        $res = Resolve-FounderRoute $case.Profile $case.Facts
        Assert-True ($res.Roles -ceq $case.Roles -and $res.Modules -ceq $case.Modules) "Unexpected Founder route for $($case.Name): roles='$($res.Roles)' modules='$($res.Modules)'."
    }
    $personalNoDisable = [pscustomobject]@{ intent = 'personal_internal'; founder = [pscustomobject]@{ enabled = $null } }
    $scopedOptIn = Resolve-FounderRoute $personalNoDisable @('explicitOptIn','productMilestoneReview')
    Assert-True ($scopedOptIn.Roles -ceq 'founder' -and $scopedOptIn.Modules -ceq 'references/synthetic-users.md') 'Explicit opt-in on personal_internal must allow one scoped analysis.'

    # Intent transition and mixed UI + Founder boundary check
    $changingProfile = [pscustomobject]@{ intent = 'unknown'; founder = [pscustomobject]@{ enabled = $null } }
    Assert-True ((Resolve-FounderRoute $changingProfile @('productStrategy')).Roles -ceq '') 'Unknown intent must start off.'
    $changingProfile.intent = 'commercial_product'
    Assert-True ((Resolve-FounderRoute $changingProfile @('productStrategy')).Roles -ceq 'founder') 'Changing intent to commercial_product must enable Founder.'
    $changingProfile.intent = 'personal_internal'
    Assert-True ((Resolve-FounderRoute $changingProfile @('productStrategy')).Roles -ceq '') 'Changing intent back to personal_internal must disable Founder.'

    $designRouterForMixed = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/smart-routing/design-routes.json')) | ConvertFrom-Json
    $mixedDesignFacts = @('materialUi', 'runnableWebUi')
    $mixedDesignRoles = foreach ($r in $designRouterForMixed.rules) {
        foreach ($cl in $r.when) { if (-not @($cl.all | Where-Object { $_ -cnotin $mixedDesignFacts }).Count) { $r.role; break } }
    }
    $mixedFounder = Resolve-FounderRoute $ekiptvProfile @('syntheticUserResearch', 'b2cConsumer', 'runnableTarget')
    Assert-True ((($mixedDesignRoles -join ',') -ceq 'design-chief,frontend-design,webapp-testing') -and $mixedFounder.Roles -ceq 'founder' -and $founderRoutes.boundaries.'design-chief' -match 'single design review') 'Mixed UI + Founder task must keep single Design Chief review and non-overlapping boundaries.'

    # Bootstrap -ProjectIntent, -DisableFounder, and preservation on repeat run
    $commercialRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'cmm-commercial')).FullName
    $null = & $apply -Profile Full -Path $commercialRepo -Goal 'CMM metrology assistant.' -ProjectIntent commercial_product
    $cmmJsonPath = Join-Path $commercialRepo 'docs/memory/project.json'
    $cmmJsonBefore = [IO.File]::ReadAllText($cmmJsonPath)
    $cmmParsed = $cmmJsonBefore | ConvertFrom-Json
    Assert-True ($cmmParsed.intent -eq 'commercial_product' -and $null -eq $cmmParsed.founder.enabled) 'Apply-Efes -ProjectIntent commercial_product must record commercial_product.'
    $cmmRepeat = & $apply -Profile Full -Path $commercialRepo -Goal 'New goal' -ProjectIntent personal_internal
    Assert-True ($cmmRepeat.Preserved -contains 'docs/memory/project.json' -and ([IO.File]::ReadAllText($cmmJsonPath) -ceq $cmmJsonBefore)) 'Repeat setup must preserve existing docs/memory/project.json.'

    $optOutRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'ekiptv-optout')).FullName
    $null = & $apply -Profile Full -Path $optOutRepo -Goal 'EKIptv player.' -ProjectIntent external_user_product -DisableFounder
    $optOutParsed = [IO.File]::ReadAllText((Join-Path $optOutRepo 'docs/memory/project.json')) | ConvertFrom-Json
    Assert-True ($optOutParsed.intent -eq 'external_user_product' -and $optOutParsed.founder.enabled -eq $false) 'Apply-Efes -DisableFounder must set founder.enabled to false.'

    # Upgrade from pre-Founder smart-routing and AGENTS.md
    $founderUpgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'founder-upgrade')).FullName
    $null = [IO.Directory]::CreateDirectory((Join-Path $founderUpgrade '.agents/skills/smart-routing'))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-founder.md') -Destination (Join-Path $founderUpgrade 'AGENTS.md')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-skill-selection.md') -Destination (Join-Path $founderUpgrade '.agents/skills/smart-routing/SKILL.md')
    Copy-Item -LiteralPath (Join-Path $source 'skills/smart-routing/design-routes.json') -Destination (Join-Path $founderUpgrade '.agents/skills/smart-routing/design-routes.json')
    $founderUpgradeRes = & $apply -Profile Full -Path $founderUpgrade
    Assert-True (($founderUpgradeRes.Updated -contains 'AGENTS.md') -and ($founderUpgradeRes.Updated -contains '.agents/skills/smart-routing') -and ($founderUpgradeRes.Added -contains '.agents/skills/founder') -and (Test-Path -LiteralPath (Join-Path $founderUpgrade '.agents/skills/smart-routing/founder-routes.json') -PathType Leaf)) 'Pre-Founder starter must upgrade cleanly and install founder-routes.json and founder skill.'
    Write-Output 'PASS Founder eligibility, routing matrix, opt-in/opt-out, mixed boundaries, and upgrades'
    }

    if ($Scope -in @('All', 'Bootstrap', 'BootstrapRegression') -and [IO.Path]::DirectorySeparatorChar -eq '\') {
        $env:PATH = $originalPath
        & (Join-Path $PSScriptRoot 'Test-ProjectBootstrap.ps1') -Source $source -FixtureRoot $root `
            -RegressionGate:($Scope -eq 'BootstrapRegression')
        $env:PATH = ''
    }

    if ($Scope -in @('All', 'Update')) {
    $savedPathForUpdate = $env:PATH
    $env:PATH = $originalPath
    try {
        . (Join-Path $source 'scripts/EfesUpdate.ps1')

        # Build a disposable local Git upstream repo simulating EFES releases v1.0.0, v1.1.0, v2.0.0-alpha.1, and v2.0.0-breaking
        $upRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'efes-upstream')).FullName
        & git -C $upRepo init -q -b main
        & git -C $upRepo config --local core.autocrlf false
        & git -C $upRepo config user.name 'EFES Test'
        & git -C $upRepo config user.email 'test@example.invalid'
        & git -C $upRepo config core.autocrlf false
        Copy-Item -LiteralPath (Join-Path $source 'efes-release.json') -Destination $upRepo
        Copy-Item -LiteralPath (Join-Path $source 'templates') -Destination $upRepo -Recurse
        Copy-Item -LiteralPath (Join-Path $source 'skills') -Destination $upRepo -Recurse
        # Release v1.0.0
        $relPath = Join-Path $upRepo 'efes-release.json'
        $utf8NoBom = [Text.UTF8Encoding]::new($false)
        $canonicalUpstream = (Read-EfesReleaseMetadata $source).repository
        [IO.File]::WriteAllText($relPath, (@{ schemaVersion=1; repository=$canonicalUpstream; version='1.0.0'; minHostManifestSchema=1; maxHostManifestSchema=1; breaking=$false } | ConvertTo-Json) + "`n", $utf8NoBom)
        & git -C $upRepo add -A
        & git -C $upRepo commit -q -m 'release v1.0.0'
        & git -C $upRepo tag -a v1.0.0 -m 'Release v1.0.0'

        # Release v1.1.0 (updates grilling/SKILL.md and starter-check/SKILL.md)
        [IO.File]::WriteAllText($relPath, (@{ schemaVersion=1; repository=$canonicalUpstream; version='1.1.0'; minHostManifestSchema=1; maxHostManifestSchema=1; breaking=$false } | ConvertTo-Json) + "`n", $utf8NoBom)
        [IO.File]::AppendAllText((Join-Path $upRepo 'skills/grilling/SKILL.md'), "`n<!-- v1.1.0 update -->`n", $utf8NoBom)
        [IO.File]::AppendAllText((Join-Path $upRepo 'skills/starter-check/SKILL.md'), "`n<!-- v1.1.0 update -->`n", $utf8NoBom)
        [IO.File]::WriteAllText((Join-Path $upRepo 'skills/grilling/extra.md'), '# Extra reference')
        $newReference = Join-Path $upRepo 'skills/grilling/references/new.md'
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $newReference))
        [IO.File]::WriteAllText($newReference, '# New reference')
        & git -C $upRepo add -A
        & git -C $upRepo commit -q -m 'release v1.1.0'
        & git -C $upRepo tag v1.1.0

        # Prerelease v2.0.0-alpha.1 (must be ignored by -Channel stable)
        [IO.File]::WriteAllText($relPath, (@{ schemaVersion=1; repository=$canonicalUpstream; version='2.0.0-alpha.1'; minHostManifestSchema=1; maxHostManifestSchema=1; breaking=$false } | ConvertTo-Json) + "`n", $utf8NoBom)
        & git -C $upRepo add -A
        & git -C $upRepo commit -q -m 'prerelease v2.0.0-alpha.1'
        & git -C $upRepo tag v2.0.0-alpha.1

        # Incompatible / breaking commit on main
        [IO.File]::WriteAllText($relPath, (@{ schemaVersion=1; repository=$canonicalUpstream; version='3.0.0'; minHostManifestSchema=99; maxHostManifestSchema=99; breaking=$true } | ConvertTo-Json) + "`n", $utf8NoBom)
        & git -C $upRepo add -A
        & git -C $upRepo commit -q -m 'breaking v3.0.0'

        # A reviewed local checkout can supply the pin even when its working tree is ahead.
        $pinnedCommit = (& git -C $upRepo rev-parse 'refs/tags/v1.0.0^{commit}').Trim()
        $localScripts = Join-Path $upRepo 'scripts'
        $null = [IO.Directory]::CreateDirectory($localScripts)
        Copy-Item -LiteralPath @($apply, (Join-Path $source 'scripts/EfesUpdate.ps1')) -Destination $localScripts
        $localApply = Join-Path $localScripts 'Apply-Efes.ps1'
        $pinnedHost = (New-Item -ItemType Directory -Path (Join-Path $root 'pinned-host')).FullName
        $pin = @{ Profile = 'Full'; Path = $pinnedHost; Offline = $true; Ref = 'v1.0.0'; ExpectedCommit = $pinnedCommit }
        $missingPin = & $localApply @pin -Mode Check
        $missingSkill = $missingPin.UpdatePlan.ComponentIdentities | Where-Object Id -eq 'skill:grilling'
        Assert-True ($missingPin.Source.Provenance -eq 'verified' -and $missingPin.Source.ResolvedRef -eq 'refs/tags/v1.0.0' -and $missingPin.Source.Commit -ceq $pinnedCommit -and $missingPin.Source.Version -eq '1.0.0') 'Offline source must resolve the approved ref and exact commit independently of the working tree.'
        Assert-True ($missingSkill.Status -eq 'missing_evidence' -and $missingSkill.Expected.Count -eq 2 -and $missingSkill.Observed.Count -eq 0 -and -not (Get-ChildItem -LiteralPath $pinnedHost -Force)) 'A blank project must have expected identities and no observed evidence or writes.'
        $pinnedInstall = & $localApply @pin
        $pinnedManifest = Read-EfesHostManifest $pinnedHost
        Assert-True ($pinnedInstall.Status -eq 'ok' -and $pinnedManifest.upstream.commit -ceq $pinnedCommit -and $pinnedManifest.upstream.ref -eq 'refs/tags/v1.0.0') 'Apply must record the approved commit and ref in the existing receipt.'
        $exactPin = & $localApply @pin -Mode Check
        $exactSkill = $exactPin.UpdatePlan.ComponentIdentities | Where-Object Id -eq 'skill:grilling'
        $grillingPath = '.agents/skills/grilling/SKILL.md'
        Assert-True ($exactSkill.Status -eq 'match' -and $exactSkill.Evidence -eq 'disk' -and $exactSkill.Observed[$grillingPath] -ceq $exactSkill.Expected[$grillingPath]) 'An exact installed file set must match the pinned hashes as disk evidence.'
        [IO.File]::AppendAllText((Join-Path $pinnedHost $grillingPath), "`nProject edit.`n", $utf8NoBom)
        $changedPin = & $localApply @pin -Mode Check
        $changedSkill = $changedPin.UpdatePlan.ComponentIdentities | Where-Object Id -eq 'skill:grilling'
        Assert-True ($changedSkill.Status -eq 'mismatch' -and $changedSkill.Observed[$grillingPath] -cne $changedSkill.Expected[$grillingPath]) 'A receipt with the correct release version must not mask a changed installed file.'
        [IO.File]::Delete((Join-Path $pinnedHost $grillingPath))
        $partialPin = & $localApply @pin -Mode Check
        $partialSkill = $partialPin.UpdatePlan.ComponentIdentities | Where-Object Id -eq 'skill:grilling'
        Assert-True ($partialSkill.Status -eq 'missing_evidence' -and $partialSkill.Observed.Count -eq 1) 'One matching copy and a receipt must not prove the missing copy.'

        $badRef = & $localApply -Path $pinnedHost -Offline -ExpectedCommit $pinnedCommit -Ref 'v99.0.0'
        $wrongCommit = & $localApply -Path $pinnedHost -Offline -ExpectedCommit $pinnedCommit -Ref 'v1.1.0'
        $wrongSource = & $localApply @pin -UpstreamUrl $upRepo
        Assert-True ($badRef.Status -eq 'error' -and $badRef.Source.Provenance -eq 'unverified' -and $wrongCommit.Status -eq 'error' -and $wrongCommit.Error -match 'approved commit' -and $wrongSource.Status -eq 'error' -and $wrongSource.Error -match 'override') 'Unavailable refs, a mismatched pin, and an upstream override must be rejected.'
        $floatingPin = & $apply -Path $pinnedHost -ExpectedCommit $pinnedCommit -Channel stable
        Assert-True ($floatingPin.Status -eq 'error' -and $floatingPin.Source.Provenance -eq 'unverified') 'An approved pin must reject a floating channel.'
        $staleCache = Join-Path $root 'pinned-cache'
        $null = [IO.Directory]::CreateDirectory((Join-Path $staleCache "trees/$pinnedCommit"))
        $stalePin = Resolve-EfesUpstream -LocalSource $upRepo -ExpectedCommit $pinnedCommit -Offline -CacheRoot $staleCache
        Assert-True (-not $stalePin.Ok -and $stalePin.Error -match 'fresh source tree') 'Pin verification must reject a pre-existing extraction.'

        # Exercise canonical ref resolution without granting the fixture network transport.
        $settings = $env:GIT_CONFIG_COUNT
        $protocols = $env:GIT_ALLOW_PROTOCOL
        $count = [int]$settings
        $key = "GIT_CONFIG_KEY_$count"
        $value = "GIT_CONFIG_VALUE_$count"
        $oldKey = [Environment]::GetEnvironmentVariable($key)
        $oldValue = [Environment]::GetEnvironmentVariable($value)
        try {
            $env:GIT_ALLOW_PROTOCOL = 'file'
            $env:GIT_CONFIG_COUNT = ($count + 1).ToString()
            [Environment]::SetEnvironmentVariable($key, "url.$upRepo.insteadOf")
            [Environment]::SetEnvironmentVariable($value, $canonicalUpstream)
            $remotePin = & $apply -Path $pinnedHost -Ref 'refs/tags/v1.0.0' -ExpectedCommit $pinnedCommit -Mode Check
            Assert-True ($remotePin.Source.Provenance -eq 'verified' -and $remotePin.Source.Repository -ceq $canonicalUpstream -and $remotePin.Source.Channel -eq 'ref' -and $remotePin.Source.Commit -ceq $pinnedCommit -and -not $remotePin.Source.FromCache) 'Canonical ref resolution must peel and fetch the approved commit through the same resolver.'
        } finally {
            $env:GIT_CONFIG_COUNT = $settings
            $env:GIT_ALLOW_PROTOCOL = $protocols
            [Environment]::SetEnvironmentVariable($key, $oldKey)
            [Environment]::SetEnvironmentVariable($value, $oldValue)
        }
        $pinnedReceipt = Join-Path $pinnedHost 'docs/efes/manifest.json'
        $pinnedManifest.schemaVersion = 99
        Write-EfesJsonFile $pinnedReceipt $pinnedManifest
        $incompatibleReceipt = [IO.File]::ReadAllText($pinnedReceipt)
        $blockedPin = & $localApply @pin
        Assert-True ($blockedPin.Status -eq 'incompatible' -and $blockedPin.UpdatePlan.ComponentIdentities.Count -eq 0 -and [IO.File]::ReadAllText($pinnedReceipt) -ceq $incompatibleReceipt) 'An incompatible host schema must block apply and produce no identity match.'
        Write-Output 'PASS pinned release provenance and exact, modified, missing, and incompatible identities'

        # 1. Clean project install pinned to v1.0.0 with commercial_product profile + exclusion
        $hostClean = (New-Item -ItemType Directory -Path (Join-Path $root 'upd-clean')).FullName
        $cleanInit = & $apply -Profile Full -Path $hostClean -Goal 'CMM product.' -ProjectIntent commercial_product -UpstreamUrl $upRepo -Ref v1.0.0 -ExcludeComponents @('skill:remotion-best-practices')
        Assert-True ($cleanInit.Status -eq 'ok' -and $cleanInit.Source.Version -eq '1.0.0') "Clean install must pin v1.0.0. $($cleanInit.Error)"
        Assert-True ($cleanInit.Source.Provenance -eq 'unverified' -and $cleanInit.UpdatePlan.ComponentIdentities.Count -eq 0) 'A legacy release label without an approved commit must remain unverified.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $hostClean '.agents/skills/remotion-best-practices'))) 'Excluded component must not be installed.'
        $man1 = Read-EfesHostManifest $hostClean
        Assert-True ($man1.schemaVersion -eq 1 -and $man1.upstream.version -eq '1.0.0' -and $man1.profile.projectIntent -eq 'commercial_product' -and ($man1.profile.excludedComponents -contains 'skill:remotion-best-practices')) 'Installed manifest must record version, commit, profile, and exclusions.'

        # 2. Current no-op on repeat run
        $manBytesBefore = [IO.File]::ReadAllText((Join-Path $hostClean 'docs/efes/manifest.json'))
        $noopUpd = & $apply -Profile Full -Path $hostClean -UpstreamUrl $upRepo -Ref v1.0.0
        Assert-True ($noopUpd.Added.Count -eq 0 -and $noopUpd.Updated.Count -eq 0 -and $noopUpd.Conflicts.Count -eq 0 -and ([IO.File]::ReadAllText((Join-Path $hostClean 'docs/efes/manifest.json')) -ceq $manBytesBefore)) 'Repeat run on current release must be a strict no-op.'

        # 3. Customize starter-check/SKILL.md, then DryRun & Apply -Channel stable (must resolve v1.1.0, skip v2.0.0-alpha.1, update grilling, preserve starter-check, keep exclusion & commercial_product)
        $customStarter = Join-Path $hostClean '.agents/skills/starter-check/SKILL.md'
        [IO.File]::WriteAllText($customStarter, '# Custom local starter-check', $utf8NoBom)
        $dryRes = & $apply -Profile Full -Path $hostClean -UpstreamUrl $upRepo -Channel stable -DryRun
        Assert-True ($dryRes.Mode -eq 'Plan' -and $dryRes.Source.Version -eq '1.1.0' -and $dryRes.Added.Count -eq 0 -and $dryRes.Updated.Count -eq 0) 'DryRun must resolve v1.1.0 and make zero writes.'
        $dryGrill = $dryRes.UpdatePlan.Items | Where-Object Id -eq 'skill:grilling'
        $dryCustom = $dryRes.UpdatePlan.Items | Where-Object Id -eq 'skill:starter-check'
        $dryExcl = $dryRes.UpdatePlan.Items | Where-Object Id -eq 'skill:remotion-best-practices'
        Assert-True ($dryGrill.State -eq 'outdated' -and $dryCustom.State -eq 'locally_modified' -and $dryExcl.State -eq 'excluded') 'DryRun plan must classify outdated, locally_modified, and excluded accurately.'

        $applyUpd = & $apply -Profile Full -Path $hostClean -UpstreamUrl $upRepo -Channel stable
        Assert-True ($applyUpd.Status -eq 'ok' -and $applyUpd.Source.Version -eq '1.1.0') 'Stable channel update must apply v1.1.0.'
        Assert-True (($applyUpd.Updated -contains '.agents/skills/grilling') -and ([IO.File]::ReadAllText((Join-Path $hostClean '.agents/skills/grilling/SKILL.md')) -match 'v1\.1\.0 update')) 'Unmodified outdated skill must auto-update.'
        Assert-True (($applyUpd.Conflicts -contains '.agents/skills/starter-check') -and ([IO.File]::ReadAllText($customStarter) -ceq '# Custom local starter-check')) 'Locally modified managed skill must be preserved byte-for-byte.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $hostClean '.agents/skills/remotion-best-practices'))) 'Excluded component must remain excluded after update.'
        $projAfter = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $hostClean 'docs/memory/project.json')))
        Assert-True ($projAfter.intent -eq 'commercial_product') 'Founder/project profile must survive updates.'

        # 4. Incompatible release on -Channel main (v3.0.0 requires schema 99) -> blocked cleanly
        $incompat = & $apply -Profile Full -Path $hostClean -UpstreamUrl $upRepo -Channel main
        Assert-True ($incompat.Status -eq 'incompatible' -and $incompat.Added.Count -eq 0 -and $incompat.Updated.Count -eq 0) 'Incompatible release must block without writing.'

        # 5. Offline / unreachable upstream -> error without touching working install
        $offline = & $apply -Profile Full -Path $hostClean -UpstreamUrl 'file:///Z:/nonexistent-efes-upstream-repo' -Channel stable
        Assert-True ($offline.Status -eq 'error' -and $offline.Error -match 'Could not reach' -and ([IO.File]::ReadAllText($customStarter) -ceq '# Custom local starter-check')) 'Offline upstream must fail cleanly and retain working install.'

        # 6. Pre-existing project without EFES + partial legacy install without manifest
        $preExist = (New-Item -ItemType Directory -Path (Join-Path $root 'upd-preexist')).FullName
        & git -C $preExist init -q
        & git -C $preExist config --local core.autocrlf false
        & git -C $preExist config user.name 'Host Dev'
        & git -C $preExist config user.email 'host@example.invalid'
        [IO.File]::WriteAllText((Join-Path $preExist 'app.py'), "print('host')`n", $utf8NoBom)
        [IO.File]::WriteAllText((Join-Path $preExist 'AGENTS.md'), "# Host custom rules`nKeep host app.`n", $utf8NoBom)
        & git -C $preExist add -A
        & git -C $preExist commit -q -m 'host initial'
        $hostHeadBefore = (& git -C $preExist rev-parse HEAD).Trim()
        $prePlan = & $apply -Profile Full -Path $preExist -Mode Check
        $preAgents = $prePlan.UpdatePlan.Items | Where-Object Id -eq 'instructions:AGENTS.md'
        Assert-True ($preAgents.State -eq 'unknown') 'Unrecognized host AGENTS.md without manifest must be classified unknown.'
        $preApplied = & $apply -Profile Full -Path $preExist -Goal 'Adopt EFES.'
        Assert-True (((& git -C $preExist rev-parse HEAD).Trim() -ceq $hostHeadBefore) -and ([IO.File]::ReadAllText((Join-Path $preExist 'app.py')) -ceq "print('host')`n") -and ([IO.File]::ReadAllText((Join-Path $preExist 'AGENTS.md')) -ceq "# Host custom rules`nKeep host app.`n")) 'Host code, Git history, and custom AGENTS.md must remain untouched.'

        # 7. Interrupted update journal recovery & rollback
        $txTest = Start-EfesTransaction $hostClean
        $targetFile = 'docs/memory/context.md'
        $origContext = [IO.File]::ReadAllText((Join-Path $hostClean $targetFile))
        Backup-EfesTxFile $txTest $hostClean $targetFile
        [IO.File]::WriteAllText((Join-Path $hostClean $targetFile), 'CORRUPTED MID-UPDATE', $utf8NoBom)
        $partialDir = 'docs/efes/new-directory'
        Backup-EfesTxFile $txTest $hostClean "$partialDir/half-written.txt"
        $null = [IO.Directory]::CreateDirectory((Join-Path $hostClean $partialDir))
        [IO.File]::WriteAllText((Join-Path $hostClean "$partialDir/half-written.txt"), 'partial', $utf8NoBom)
        [IO.File]::WriteAllText((Join-Path $hostClean "$partialDir/user.txt"), 'user file added after interruption', $utf8NoBom)
        foreach ($mode in 'Check', 'Plan') {
            $recoveryBlocked = $false
            try { $null = & $apply -Profile Full -Path $hostClean -Mode $mode } catch { $recoveryBlocked = $_.Exception.Message -match 'interrupted.*-Mode Apply' }
            Assert-True ($recoveryBlocked -and [IO.File]::Exists($txTest.JournalPath) -and ([IO.File]::ReadAllText((Join-Path $hostClean $targetFile)) -ceq 'CORRUPTED MID-UPDATE')) "$mode must leave interrupted update files untouched."
        }
        $afterCrash = & $apply -Profile Full -Path $hostClean -UpstreamUrl $upRepo -Ref v1.1.0
        Assert-True ($afterCrash.Transaction.Recovered -and ([IO.File]::ReadAllText((Join-Path $hostClean $targetFile)) -ceq $origContext) -and
            -not [IO.File]::Exists((Join-Path $hostClean "$partialDir/half-written.txt")) -and
            [IO.File]::ReadAllText((Join-Path $hostClean "$partialDir/user.txt")) -ceq 'user file added after interruption') 'Recovery must restore journaled files and preserve unrelated files added after interruption.'

        $blockedHost = (New-Item -ItemType Directory -Path (Join-Path $root 'upd-blocked')).FullName
        $null = & $apply -Profile Full -Path $blockedHost -UpstreamUrl $upRepo -Ref v1.0.0
        $blockedLayout = Join-Path $blockedHost '.agents/skills/grilling'
        $entryBefore = Get-FileHash -LiteralPath (Join-Path $blockedLayout 'SKILL.md')
        $blockedPath = Join-Path $blockedLayout 'references/new.md'
        $null = [IO.Directory]::CreateDirectory($blockedPath)
        $blockedCompanion = & $apply -Profile Full -Path $blockedHost -UpstreamUrl $upRepo -Ref v1.1.0
        Assert-True (($blockedCompanion.Conflicts -contains '.agents/skills/grilling') -and
            ((Get-FileHash -LiteralPath $entryBefore.Path).Hash -eq $entryBefore.Hash) -and
            [IO.Directory]::Exists($blockedPath) -and
            -not [IO.File]::Exists((Join-Path $blockedLayout 'extra.md'))) 'A blocked companion must preserve the layout without partially adding companions.'
        Assert-True ([IO.File]::Exists((Join-Path $blockedHost '.claude/skills/grilling/references/new.md'))) 'An unobstructed skill copy should still update.'

        $failedTx = Start-EfesTransaction $hostClean
        Backup-EfesTxFile $failedTx $hostClean $targetFile
        $legacyJournal = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($failedTx.JournalPath))
        $legacyJournal.PSObject.Properties.Remove('createdDirectories')
        Write-EfesJsonFile $failedTx.JournalPath $legacyJournal
        $backup = Join-Path $failedTx.Dir $failedTx.Backups[$targetFile]
        [IO.File]::Delete((Join-Path $hostClean $targetFile))
        $null = [IO.Directory]::CreateDirectory((Join-Path $hostClean $targetFile))
        $failedRecovery = $false
        try { $null = & $apply -Profile Full -Path $hostClean } catch { $failedRecovery = $_.Exception.Message -match 'recovery|Incompatible path' }
        Assert-True ($failedRecovery -and [IO.File]::Exists($backup) -and [IO.File]::Exists($failedTx.JournalPath)) 'A blocked recovery must retain the journal and original bytes.'
        [IO.Directory]::Delete((Join-Path $hostClean $targetFile))
        $retriedRecovery = & $apply -Profile Full -Path $hostClean -UpstreamUrl $upRepo -Ref v1.1.0
        Assert-True ($retriedRecovery.Transaction.Recovered -and ([IO.File]::ReadAllText((Join-Path $hostClean $targetFile)) -ceq $origContext)) 'After the path is fixed, recovery must restore the original bytes.'

        $freshCrash = (New-Item -ItemType Directory -Path (Join-Path $root 'upd-fresh-crash')).FullName
        $freshTx = Start-EfesTransaction $freshCrash
        $newSkill = '.agents/skills/using-superpowers'
        $freshFiles = @("$newSkill/SKILL.md", "$newSkill/references/antigravity-tools.md")
        Backup-EfesTxFile $freshTx $freshCrash $freshFiles
        foreach ($rel in $freshFiles) {
            $file = Join-Path $freshCrash $rel
            $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $file))
            [IO.File]::WriteAllText($file, 'Interrupted install')
        }
        $freshRetry = & $apply -Profile Full -Path $freshCrash
        Assert-True ($freshRetry.Transaction.Recovered -and ($freshRetry.Added -contains $newSkill) -and $freshRetry.Conflicts.Count -eq 0) 'Recovery must allow an interrupted fresh skill to be reinstalled.'

        $manifestPath = Join-Path $hostClean 'docs/efes/manifest.json'
        $storedManifest = [IO.File]::ReadAllText($manifestPath)
        [IO.File]::WriteAllText($manifestPath, '{')
        $brokenManifest = $false
        try { $null = & $apply -Profile Full -Path $hostClean } catch { $brokenManifest = $_.Exception.Message -match 'Invalid Efes manifest' }
        Assert-True ($brokenManifest -and ([IO.File]::ReadAllText($manifestPath) -ceq '{')) 'A damaged manifest must be preserved.'
        [IO.File]::WriteAllText($manifestPath, $storedManifest)

        $badJournal = Start-EfesTransaction $hostClean
        Backup-EfesTxFile $badJournal $hostClean $targetFile
        [IO.File]::WriteAllText($badJournal.JournalPath, '{')
        $malformedRecovery = $false
        try { $null = & $apply -Profile Full -Path $hostClean } catch { $malformedRecovery = $_.Exception.Message -match 'journal' }
        Assert-True ($malformedRecovery -and [IO.File]::Exists($badJournal.JournalPath)) 'A malformed journal must be preserved for recovery.'
        Write-Output 'PASS Smart Version Control: SemVer stable resolution, 3-way diff, exclusions, incompatibility, offline, legacy, and rollback'
    } finally {
        $env:PATH = $savedPathForUpdate
    }
    }

    if ($Scope -in @('All', 'Upgrades')) {
    $advisorUpgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'advisor upgrade')).FullName
    foreach ($name in @('smart-routing', 'design-chief', 'frontend-design')) {
        $null = [IO.Directory]::CreateDirectory((Join-Path $advisorUpgrade ".agents/skills/$name"))
    }
    $priorRouter = Join-Path $advisorUpgrade '.agents/skills/smart-routing/SKILL.md'
    $priorChief = Join-Path $advisorUpgrade '.agents/skills/design-chief/SKILL.md'
    $customAdvisor = Join-Path $advisorUpgrade '.agents/skills/frontend-design/SKILL.md'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-skill-selection.md') -Destination $priorRouter
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/design-chief-before-advisors.md') -Destination $priorChief
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-design-advisors.md') -Destination (Join-Path $advisorUpgrade 'AGENTS.md')
    [IO.File]::WriteAllText($customAdvisor, 'Existing frontend guidance.')
    $advisorUpgradeResult = & $apply -Profile Full -Path $advisorUpgrade
    foreach ($path in @('AGENTS.md', '.agents/skills/smart-routing', '.agents/skills/design-chief')) {
        Assert-True ($advisorUpgradeResult.Updated -contains $path) "The prior known design bundle must update: $path."
    }
    Assert-True (Test-Path -LiteralPath (Join-Path $advisorUpgrade '.agents/skills/smart-routing/design-routes.json') -PathType Leaf) 'The known router upgrade must install its rules.'
    Assert-True (($advisorUpgradeResult.Conflicts -contains '.agents/skills/frontend-design') -and [IO.File]::ReadAllText($customAdvisor) -ceq 'Existing frontend guidance.') 'Preserve an existing customized advisor.'
    Write-Output 'PASS known design guidance upgrades and customized advisor preservation'

    $expectedAntsRouter = (Get-FileHash -LiteralPath (Join-Path $fresh '.agents/skills/smart-routing/SKILL.md')).Hash
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/design-chief-before-quality-first.md') -Destination $priorChief -Force
    $qualityUpgrade = & $apply -Profile Full -Path $advisorUpgrade
    Assert-True ($qualityUpgrade.Updated -contains '.agents/skills/design-chief') 'Upgrade design-chief to the current design guidance.'
    Assert-True ((Get-FileHash -LiteralPath (Join-Path $advisorUpgrade '.agents/skills/design-chief/SKILL.md')).Hash -eq (Get-FileHash -LiteralPath (Join-Path $fresh '.agents/skills/design-chief/SKILL.md')).Hash) 'Upgraded design-chief must match a fresh install.'
    Assert-True (([IO.File]::ReadAllText($customAdvisor)) -ceq 'Existing frontend guidance.') 'Design guidance upgrades must preserve custom advisor content.'
    Write-Output 'PASS quality-first guidance upgrades existing design bundles'

    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-skill-selection.md') -Destination $priorRouter -Force
    $selectionUpgrade = & $apply -Profile Full -Path $advisorUpgrade
    Assert-True ($selectionUpgrade.Updated -contains '.agents/skills/smart-routing' -and
        (Get-FileHash $priorRouter).Hash -eq $expectedAntsRouter -and
        [IO.File]::ReadAllText($customAdvisor) -ceq 'Existing frontend guidance.') 'Upgrade the previous stock router while preserving custom guidance.'
    Write-Output 'PASS project skill selection upgrades the prior stock router'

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
    $withoutMap = & $apply -Profile Full -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($withoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'material UI' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade the exact old routing rule without enabling an unavailable map helper.'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-worker-minimum.md') -Destination $noMapRules -Force
    $olderWithoutMap = & $apply -Profile Full -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($olderWithoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'standalone design review' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade any recognized stock rules when map helpers are unavailable.'
    $preAntsNoMap = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'fixtures/project-rules-before-ants.md'))
    $preAntsQuery = $preAntsNoMap -split '\r?\n' | Where-Object { $_ -like 'At the start of every coding task,*' }
    [IO.File]::WriteAllText($noMapRules, $preAntsNoMap.Replace($preAntsQuery, '').TrimEnd() + [Environment]::NewLine)
    $antsWithoutMap = & $apply -Profile Full -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($antsWithoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'Head Ant' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade pre-Ants stock rules without enabling an unavailable map helper.'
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
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-skill-selection.md') -Destination $oldRouting
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-skill-selection.md') -Destination $priorChiefRouting
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-worker-minimum.md') -Destination (Join-Path $upgrade 'AGENTS.md')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/wrap-session-before-checkpoints.md') -Destination $oldWrap
    [IO.File]::WriteAllText($ownChief, 'Project-defined design workflow.')
    [IO.File]::WriteAllText($ownWrap, 'Project-defined handoff workflow.')
    [IO.File]::WriteAllText($ownNav, 'Project-defined navigation workflow.')
    $upgraded = & $apply -Profile Full -Path $upgrade
    Assert-True ($upgraded.Updated -contains 'AGENTS.md') 'Restore efesmap startup rules for a recognized starter that previously lacked the query helper.'
    Assert-True ($upgraded.Updated -contains '.agents/skills/smart-routing') 'Update the known previous Smart Routing skill to route design work.'
    Assert-True ($upgraded.Updated -contains '.claude/skills/smart-routing') 'Update the first Design Chief routing skill to Smart Office.'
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
    Assert-True ($rules -match 'first prompt each local day' -and $rules -match 'efes-code-map/Query-CodeMap\.ps1') 'A fresh project must refresh efesmap daily.'
    Assert-True ($rules -match 'fall back to targeted search') 'Source fallback required.'
    Assert-True ($rules -match 'Read `docs/memory/decisions\.md` when a decision affects the task') 'A fresh project must load decision history on demand.'
    Assert-True ((Get-Content -LiteralPath (Join-Path $fresh 'CLAUDE.md') -Raw).Trim() -eq '@AGENTS.md') 'Claude should import the shared rule.'
    Assert-True (Test-Path -LiteralPath (Join-Path $fresh '.agents/skills/efes-code-map/Query-CodeMap.ps1')) 'The code-map command must ship with the skill.'

    $compatible = (New-Item -ItemType Directory -Path (Join-Path $root 'compatible rules')).FullName
    $customAgent = Join-Path $compatible 'AGENTS.md'
    $customClaude = Join-Path $compatible 'CLAUDE.md'
    $originalRules = "# Project rules"+[Environment]::NewLine+"Use the project tests."
    [IO.File]::WriteAllText($customAgent, $originalRules)
    [IO.File]::WriteAllText($customClaude, 'Use the release checklist.')
    $adoptedRules = & $apply -Profile Full -Path $compatible -AdoptRules AGENTS.md,CLAUDE.md
    Assert-True ($adoptedRules.Updated.Count -eq 2) 'Compatible rules should be updated.'
    $agentText = [IO.File]::ReadAllText($customAgent)
    $claudeText = [IO.File]::ReadAllText($customClaude)
    Assert-True ($agentText.StartsWith($originalRules) -and $agentText -match 'first prompt each local day') 'Adoption did not preserve and extend AGENTS.md.'
    Assert-True ($claudeText.StartsWith('Use the release checklist.') -and $claudeText -match '@AGENTS\.md') 'Adoption did not preserve and extend CLAUDE.md.'
    $repeatRules = & $apply -Profile Full -Path $compatible -AdoptRules AGENTS.md,CLAUDE.md
    Assert-True ($repeatRules.Updated.Count -eq 0 -and [IO.File]::ReadAllText($customAgent) -ceq $agentText) 'Rule adoption should be idempotent.'
    [IO.File]::WriteAllText($customAgent, 'Never use efesmap for discovery.')
    $clash = & $apply -Profile Full -Path $compatible -AdoptRules AGENTS.md
    Assert-True ($clash.Conflicts -contains 'AGENTS.md' -and [IO.File]::ReadAllText($customAgent) -ceq 'Never use efesmap for discovery.') 'A conflicting efesmap rule must be preserved.'
    Write-Output 'PASS compatible rule adoption, repeat apply, and conflicting rule'

    $retrySkill = Join-Path $fresh '.agents/skills/grilling/SKILL.md'
    $skillBody = [IO.File]::ReadAllText($retrySkill)
    $lf = $skillBody -replace '\r\n', [char] 10
    $otherEnding = if ($skillBody -ceq $lf) { $lf.Replace([string] [char] 10, ([string] [char] 13 + [char] 10)) } else { $lf }
    [IO.File]::WriteAllText($retrySkill, $otherEnding)
    $equivalentImport = Join-Path $fresh 'CLAUDE.md'
    [IO.File]::WriteAllText($equivalentImport, '@./AGENTS.md')
    $license=Join-Path $fresh '.agents/skills/frontend-design/LICENSE.txt'
    $lf=[IO.File]::ReadAllText($license).Replace([string][char]13,'')
    [IO.File]::WriteAllText($license,$lf.Replace([string][char]10,[Environment]::NewLine))
    $equivalent = & $apply -Profile Full -Path $fresh
    Assert-True ($equivalent.Preserved -contains '.agents/skills/frontend-design') 'License line endings must agree with the catalog.'
    Assert-True ($equivalent.Preserved -contains '.agents/skills/grilling') 'Line endings must not make an identical Markdown skill conflict.'
    Assert-True ($equivalent.Preserved -contains 'CLAUDE.md' -and [IO.File]::ReadAllText($equivalentImport) -ceq '@./AGENTS.md') 'Keep an equivalent native import.'
    Write-Output 'PASS equivalent Linux and Windows skill text and Claude import'

    $blockedSkills = (New-Item -ItemType Directory -Path (Join-Path $root 'blocked query rule')).FullName
    $blockedRules = Join-Path $blockedSkills 'AGENTS.md'
    [IO.File]::WriteAllText($blockedRules, 'Keep the project tests green.')
    foreach ($native in '.agents', '.claude') { [IO.File]::WriteAllText((Join-Path $blockedSkills $native), 'Project-owned path') }
    $noQuery = & $apply -Profile Full -Path $blockedSkills -AdoptRules AGENTS.md
    Assert-True ($noQuery.Conflicts -like '*/efes-code-map') 'Report the unavailable query bundles.'
    Assert-True ([IO.File]::ReadAllText($blockedRules) -ceq 'Keep the project tests green.') 'Avoid adding a rule whose helper cannot run.'
    foreach ($native in '.agents', '.claude') { [IO.File]::Delete((Join-Path $blockedSkills $native)) }
    $recovered = & $apply -Profile Full -Path $blockedSkills -AdoptRules AGENTS.md
    Assert-True ($recovered.Updated -contains 'AGENTS.md') 'Activate the graph rule when the bundle becomes available.'
    Write-Output 'PASS query rule waits for a native helper and reapply recovers'
    }


    if ($Scope -in @('All', 'Safety')) {
    Assert-True (Test-Path (Join-Path $source 'tools/efesmap/src/main.rs')) 'Native efesmap source must ship.'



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
    $adopt = & $apply -Profile Full -Path $existing -Goal 'Work on this project.'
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
        $blockedPlan = & $apply -Profile Full -Path $linked -DryRun
        $blockedSkill = $blockedPlan.UpdatePlan.Items | Where-Object Id -eq 'skill:grilling'
        Assert-True ($blockedSkill.State -eq 'unknown' -and $blockedSkill.Reason -match 'Incompatible path') 'A linked skill parent must be reported as a planning conflict.'
        $linkResult = & $apply -Profile Full -Path $linked -Goal 'Do not follow links.'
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
        $nested = & $apply -Profile Full -Path $nestedRoot
        Assert-True ($nested.Conflicts -contains '.claude/skills/using-superpowers') 'Setup followed a link inside an existing skill.'
    } finally {
        [IO.Directory]::Delete($referenceLink)
    }
    Write-Output 'PASS nested skill link is preserved and reported'

    $env:PATH = $originalPath
    $withPath = (New-Item -ItemType Directory -Path (Join-Path $root 'normal PATH')).FullName
    $normal = & $apply -Profile Full -Path $withPath
    Assert-True ($normal.Added -contains 'AGENTS.md') 'A normal PATH must not break setup outside a Git repo.'
    Write-Output 'PASS fresh non-Git project with normal PATH'

    if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
        $renamed = (New-Item -ItemType Directory -Path (Join-Path $root 'renamed')).FullName
        & git -C $renamed init -q
        & git -C $renamed config --local core.autocrlf false
        $oldRule = Join-Path $renamed 'AGENTS.md'
        [IO.File]::WriteAllText($oldRule, 'Project rules.')
        & git -C $renamed add -- AGENTS.md
        & git -C $renamed -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'Seed project rules'
        Assert-True ($LASTEXITCODE -eq 0) 'Could not seed the rename fixture.'
        & git -C $renamed mv -- AGENTS.md PROJECT-RULES.md
        Assert-True ($LASTEXITCODE -eq 0) 'Could not stage the rename fixture.'
        $renamedResult = & $apply -Profile Full -Path $renamed
        Assert-True (-not (Test-Path -LiteralPath $oldRule)) 'Setup recreated the original file after a staged rename.'
        Assert-True ($renamedResult.Conflicts -contains 'AGENTS.md') 'The renamed path should be reported as preserved.'
        Assert-True ((Get-Content -LiteralPath (Join-Path $renamed 'PROJECT-RULES.md') -Raw) -eq 'Project rules.') 'Setup changed the renamed file.'
        Write-Output 'PASS staged rename stays intact'

        $cpRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'checkpoints')).FullName
        & git -C $cpRepo init -q
        & git -C $cpRepo config --local core.autocrlf false
        $null = & $apply -Profile Full -Path $cpRepo -Goal 'Verify local checkpoint ignore and revision staleness.'
        & git -C $cpRepo check-ignore --quiet -- docs/memory/checkpoints/sample.md
        Assert-True ($LASTEXITCODE -eq 0) 'Fresh project .gitignore must exclude local checkpoints from Git.'
        & git -C $cpRepo check-ignore --quiet -- .efesmap/probe
        Assert-True ($LASTEXITCODE -eq 0) 'Fresh project .gitignore must exclude local efesmap cache from Git.'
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
        & git -C $guarded config --local core.autocrlf false
        $singleSkill = Join-Path $guarded '.agents/skills/efes-code-map'
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $singleSkill))
        [IO.File]::WriteAllText($singleSkill, 'Previous tracked file.')
        $oldDocs = Join-Path $guarded 'docs'
        [IO.File]::WriteAllText($oldDocs, 'Previous tracked file.')
        & git -C $guarded add -- .
        Assert-True ($LASTEXITCODE -eq 0) 'Could not seed deleted-path fixtures.'
        [IO.File]::Delete($singleSkill)
        [IO.File]::Delete($oldDocs)
        $regular = & $apply -Profile Full -Path $guarded
        Assert-True (-not (Test-Path -LiteralPath $singleSkill) -and -not (Test-Path -LiteralPath $oldDocs)) 'Preserve deleted tracked paths even when setup wants to create directories there.'
        Assert-True ($regular.Conflicts -contains '.agents/skills/efes-code-map') 'Report the deleted skill path.'
        Write-Output 'PASS deleted tracked parent and exact skill paths stay absent'
        $retiredProject=(New-Item -ItemType Directory -Path (Join-Path $root 'retired companion')).FullName
        & git -C $retiredProject init -q
        & git -C $retiredProject config --local core.autocrlf false
        $null=& $apply -Profile Full -Path $retiredProject
        $legacyPath='.agents/skills/smart-routing/office-routes.json'
        $legacyJson = "{`n  `"schemaVersion`": 1,`n  `"workerChecks`": [`"dispatchable`", `"sameProvider`", `"accessVerified`", `"contextFits`", `"modelConfirmed`", `"effortConfirmed`", `"slotAvailable`"],`n  `"stages`": [`n    { `"name`": `"Intake`", `"tier`": `"cheapest-fast`", `"when`": [], `"requires`": [`"readOnly`", `"inputSupported`", `"samplePassed`"] },`n    { `"name`": `"Assembly`", `"tier`": `"Sol`", `"when`": [`"outputsToCombine`"], `"requires`": [`"contractFrozen`", `"exclusivePaths`", `"baselineCaptured`"] },`n    { `"name`": `"QA`", `"tier`": `"Astra`", `"when`": [`"runChanges`"], `"requires`": [`"readOnly`", `"baselineCaptured`", `"isolatedDiff`"] },`n    { `"name`": `"Desk Ops`", `"tier`": `"cheapest-fast`", `"when`": [`"housekeepingRequested`"], `"requires`": [`"scopedPermissions`"] }`n  ],`n  `"intakeChecks`": {`n    `"astraOrSolDocument`": [`"terraConfirmed`", `"highOrHigher`"],`n    `"complexDocument`": [`"highOrHigher`", `"deepReadVerified`"],`n    `"video`": [`"requestedTracksVerified`", `"timestampsVerified`"]`n  },`n  `"reviewScope`": [`"createdThisRun`", `"changedThisRun`"],`n  `"pushChecks`": [`"pushRequested`", `"exactActionAuthorized`", `"leadVerifiedTests`", `"leadVerifiedDiff`", `"leadVerifiedRemote`", `"leadVerifiedBranch`", `"unchangedSinceApproval`", `"normalPush`", `"delegatedPermission`"]`n}`n"
        [IO.File]::WriteAllText((Join-Path $retiredProject $legacyPath), $legacyJson)
        & git -C $retiredProject add -- $legacyPath
        $retirement=& $apply -Profile Full -Path $retiredProject
        Assert-True (-not (Test-Path (Join-Path $retiredProject $legacyPath)) -and $retirement.Transaction.Backup) 'Retire only recognized obsolete companions and back them up.'
        $repeat=& $apply -Profile Full -Path $retiredProject
        Assert-True (-not $repeat.Conflicts -and -not $repeat.Updated) 'Retired companions must not cause a repeat conflict.'

        $corrupt = (New-Item -ItemType Directory -Path (Join-Path $root 'unreadable index')).FullName
        & git -C $corrupt init -q
        & git -C $corrupt config --local core.autocrlf false
        [IO.File]::WriteAllText((Join-Path $corrupt '.git/index'), 'bad index')
        $blockedGit = $false
        try { $null = & $apply -Profile Full -Path $corrupt } catch { $blockedGit = $_.Exception.Message -match 'Git.+(state|index)' }
        Assert-True ($blockedGit -and -not (Test-Path -LiteralPath (Join-Path $corrupt 'AGENTS.md'))) 'A failed Git state check must stop setup before it writes.'
        # GitHub Actions pwsh dot-sources scripts and exits with any lingering $LASTEXITCODE.
        $global:LASTEXITCODE = 0
        Write-Output 'PASS corrupt Git index blocks setup before writes'

        # Pure-.NET hashing check (no Get-FileHash dependency in restricted AppContainers)
        Assert-True ([IO.File]::ReadAllText((Join-Path $source 'scripts/EfesUpdate.ps1')) -notmatch '\bGet-FileHash\b') 'EfesUpdate.ps1 must not call Get-FileHash.'
        Assert-True ([IO.File]::ReadAllText((Join-Path $source 'scripts/Install-EfesMap.ps1')) -notmatch '\bGet-FileHash\b') 'Install-EfesMap.ps1 must not call Get-FileHash.'

        # .gitignore safe idempotent merge (LF + CRLF preservation, partial entries, read-only conflict)
        $giLf = (New-Item -ItemType Directory -Path (Join-Path $root 'gi-lf')).FullName
        [IO.File]::WriteAllText((Join-Path $giLf '.gitignore'), "node_modules/`n/.efesmap/`n", [Text.UTF8Encoding]::new($false))
        $giLfRes = & $apply -Profile Full -Path $giLf -Goal 'LF gitignore test.'
        $giLfText = [IO.File]::ReadAllText((Join-Path $giLf '.gitignore'))
        Assert-True (($giLfRes.Updated -contains '.gitignore') -and -not $giLfText.Contains("`r`n") -and
            $giLfText -match '(?m)^# EFES$' -and $giLfText -match '(?m)^/docs/memory/checkpoints/$' -and
            $giLfText -match '(?m)^/\.efes-update-\*/$' -and
            ([regex]::Matches($giLfText, '(?m)^/?\.efesmap/$').Count -eq 1)) 'LF .gitignore must append only missing entries without CRLF or duplicates.'
        $giLfRepeat = & $apply -Profile Full -Path $giLf -Goal 'LF gitignore test.'
        Assert-True (($giLfRepeat.Preserved -contains '.gitignore') -and $giLfRepeat.Updated.Count -eq 0 -and $giLfRepeat.Conflicts.Count -eq 0) 'Repeat .gitignore merge must be a no-op.'

        $giCrlf = (New-Item -ItemType Directory -Path (Join-Path $root 'gi-crlf')).FullName
        [IO.File]::WriteAllText((Join-Path $giCrlf '.gitignore'), "dist/`r`n*.log`r`n", [Text.UTF8Encoding]::new($false))
        $giCrlfRes = & $apply -Profile Full -Path $giCrlf -Goal 'CRLF gitignore test.'
        $giCrlfText = [IO.File]::ReadAllText((Join-Path $giCrlf '.gitignore'))
        Assert-True (($giCrlfRes.Updated -contains '.gitignore') -and $giCrlfText.Contains("`r`n") -and
            ($giCrlfText -notmatch '(?<!\r)\n')) 'CRLF .gitignore must preserve CRLF line endings.'

        $giNoSlash = (New-Item -ItemType Directory -Path (Join-Path $root 'gi-noslash')).FullName
        [IO.File]::WriteAllText((Join-Path $giNoSlash '.gitignore'), "docs/memory/checkpoints`n.efesmap`n.efes-update-*`n", [Text.UTF8Encoding]::new($false))
        $giNoSlashRes = & $apply -Profile Full -Path $giNoSlash -Goal 'No trailing slash gitignore test.'
        $giNoSlashText = [IO.File]::ReadAllText((Join-Path $giNoSlash '.gitignore'))
        Assert-True (($giNoSlashRes.Preserved -contains '.gitignore') -and -not ($giNoSlashRes.Updated -contains '.gitignore') -and
            $giNoSlashText -ceq "docs/memory/checkpoints`n.efesmap`n.efes-update-*`n") 'Pre-existing .gitignore entries without trailing slash must not be duplicated.'

        $giRo = (New-Item -ItemType Directory -Path (Join-Path $root 'gi-readonly')).FullName
        $giRoPath = Join-Path $giRo '.gitignore'
        [IO.File]::WriteAllText($giRoPath, "build/`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::SetAttributes($giRoPath, ([IO.File]::GetAttributes($giRoPath) -bor [IO.FileAttributes]::ReadOnly))
        try {
            $giRoDry = & $apply -Profile Full -Path $giRo -Goal 'Readonly gitignore test.' -DryRun
            Assert-True (($giRoDry.Conflicts -contains '.gitignore') -and
                (@($giRoDry.ConflictDetails | Where-Object { $_.Path -eq '.gitignore' -and $_.Kind -eq 'incompatible_path' }).Count -eq 1)) 'DryRun must report read-only .gitignore incompatible_path conflict.'
            $giRoRes = & $apply -Profile Full -Path $giRo -Goal 'Readonly gitignore test.'
            Assert-True (($giRoRes.Conflicts -contains '.gitignore') -and
                (@($giRoRes.ConflictDetails | Where-Object { $_.Path -eq '.gitignore' -and $_.Kind -eq 'incompatible_path' }).Count -eq 1)) 'Read-only .gitignore must report incompatible_path conflict.'
        } finally {
            [IO.File]::SetAttributes($giRoPath, ([IO.File]::GetAttributes($giRoPath) -band (-bnot [IO.FileAttributes]::ReadOnly)))
        }
        Write-Output 'PASS .gitignore safe idempotent merge (LF, CRLF, no-slash, read-only DryRun/Apply conflict)'

        # Invalid docs/memory/project.json in non-codex path + DryRun ConflictDetails
        $badProj = (New-Item -ItemType Directory -Path (Join-Path $root 'bad-project-json')).FullName
        & git -C $badProj init -q
        & git -C $badProj config --local core.autocrlf false
        $null = [IO.Directory]::CreateDirectory((Join-Path $badProj 'docs/memory'))
        [IO.File]::WriteAllText((Join-Path $badProj 'docs/memory/project.json'), '{not valid json', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $badProj 'AGENTS.md'), "# My custom rules`nAlways keep this.`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $badProj 'CLAUDE.md'), "# My Claude notes`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $badProj 'GEMINI.md'), "# My Gemini notes`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $badProj '.gitignore'), "node_modules/`n", [Text.UTF8Encoding]::new($false))
        & git -C $badProj add -- .
        & git -C $badProj -c user.name='Efes Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -q -m 'seed'
        [IO.File]::Delete((Join-Path $badProj '.gitignore'))
        $null = [IO.Directory]::CreateDirectory((Join-Path $badProj '.agents/skills/ponytail'))
        [IO.File]::WriteAllText((Join-Path $badProj '.agents/skills/ponytail/SKILL.md'), 'Custom ponytail skill', [Text.UTF8Encoding]::new($false))
        $badDry = & $apply -Profile Full -Path $badProj -DryRun
        Assert-True ($badDry.ConflictDetails -and $badDry.ConflictDetails.Count -ge 5) 'DryRun must populate structured ConflictDetails for catalog and non-catalog conflicts.'
        foreach ($d in $badDry.ConflictDetails) {
            Assert-True ($d.Id -and $d.Path -and $d.Kind -and $d.Reason -and $d.RecommendedAction -and ($null -ne $d.ResolvableWith)) 'Each ConflictDetails entry must expose all required fields.'
        }
        Assert-True (@($badDry.ConflictDetails | Where-Object { $_.Path -eq 'docs/memory/project.json' -and $_.Kind -eq 'invalid_json' }).Count -eq 1) 'DryRun must report invalid docs/memory/project.json.'
        Assert-True (@($badDry.ConflictDetails | Where-Object { $_.Path -eq '.gitignore' -and $_.Kind -eq 'tracked_deletion' }).Count -eq 1) 'DryRun must report deleted tracked .gitignore.'
        Assert-True (@($badDry.ConflictDetails | Where-Object { $_.Path -eq 'AGENTS.md' -and $_.Kind -eq 'existing_custom_rules' }).Count -eq 1) 'DryRun must report custom AGENTS.md.'
        Assert-True (@($badDry.ConflictDetails | Where-Object { $_.Path -eq 'CLAUDE.md' -and $_.Kind -eq 'existing_custom_rules' }).Count -eq 1) 'DryRun must report custom CLAUDE.md.'
        Assert-True (@($badDry.ConflictDetails | Where-Object { $_.Path -eq 'GEMINI.md' -and $_.Kind -eq 'existing_custom_rules' }).Count -eq 1) 'DryRun must report custom GEMINI.md.'
        Assert-True (@($badDry.ConflictDetails | Where-Object { $_.Path -eq '.agents/skills/ponytail' -and $_.Kind -eq 'unknown_skill' }).Count -eq 1) 'DryRun must report unknown skill.'

        $badApply = & $apply -Profile Full -Path $badProj -Goal 'Survive bad project.json'
        Assert-True ($badApply.Status -eq 'ok' -and -not $badApply.Transaction.RolledBack -and
            ($badApply.Conflicts -contains 'docs/memory/project.json') -and
            ($badApply.Conflicts -contains '.gitignore') -and
            -not [IO.File]::Exists((Join-Path $badProj '.gitignore')) -and
            ([IO.File]::ReadAllText((Join-Path $badProj 'docs/memory/project.json')) -ceq '{not valid json')) 'Apply must record invalid project.json and deleted .gitignore as conflicts without rolling back.'
        Assert-True ($badApply.Added -contains 'docs/memory/context.md' -and $badApply.Conflicts -contains 'GEMINI.md') 'Apply must continue safe writes and report GEMINI.md conflict.'
        Write-Output 'PASS invalid project.json conflict, GEMINI.md detection, and DryRun ConflictDetails'

        # -ResolveConflicts Merge: marker-block insert, stale marker update, user text preservation, repeat-run idempotency
        $mergeRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'resolve-merge')).FullName
        [IO.File]::WriteAllText((Join-Path $mergeRepo 'AGENTS.md'), "# User Rules`nKeep user line 1.`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $mergeRepo 'CLAUDE.md'), "User Claude preamble.`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $mergeRepo 'GEMINI.md'), "User Gemini preamble.`n", [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $mergeRepo '.gitignore'), "dist/`n", [Text.UTF8Encoding]::new($false))
        $null = [IO.Directory]::CreateDirectory((Join-Path $mergeRepo '.agents/skills/ponytail'))
        [IO.File]::WriteAllText((Join-Path $mergeRepo '.agents/skills/ponytail/SKILL.md'), 'Local custom ponytail', [Text.UTF8Encoding]::new($false))
        $null = [IO.Directory]::CreateDirectory((Join-Path $mergeRepo 'docs/memory'))
        [IO.File]::WriteAllText((Join-Path $mergeRepo 'docs/memory/context.md'), 'Existing context.', [Text.UTF8Encoding]::new($false))

        $mergeDry = & $apply -Profile Full -Path $mergeRepo -Goal 'Merge test' -ResolveConflicts Merge -DryRun
        $mergeDryDetailPaths = @($mergeDry.ConflictDetails | ForEach-Object { $_.Path } | Select-Object -Unique | Sort-Object)
        $mergeDryConflictList = @($mergeDry.Conflicts | Select-Object -Unique | Sort-Object)
        Assert-True (($mergeDryConflictList -join '|') -ceq ($mergeDryDetailPaths -join '|') -and
            ($mergeDry.Conflicts -contains '.agents/skills/ponytail') -and
            -not ($mergeDry.Conflicts -contains 'AGENTS.md') -and
            -not ($mergeDry.Conflicts -contains 'CLAUDE.md') -and
            -not ($mergeDry.Conflicts -contains 'instructions:AGENTS.md') -and
            -not ($mergeDry.Conflicts -contains 'instructions:CLAUDE.md')) 'DryRun Merge Conflicts must match unresolved ConflictDetails without resolved instruction/skill IDs.'

        $mergeRes = & $apply -Profile Full -Path $mergeRepo -Goal 'Merge test' -ResolveConflicts Merge
        Assert-True ($mergeRes.Status -eq 'ok' -and ($mergeRes.Updated -contains 'AGENTS.md') -and ($mergeRes.Updated -contains 'CLAUDE.md') -and
            ($mergeRes.Updated -contains 'GEMINI.md') -and ($mergeRes.Updated -contains '.gitignore') -and
            ($mergeRes.Conflicts -contains '.agents/skills/ponytail')) 'Merge must update rules and .gitignore while preserving locally modified skills.'
        $mergedAgents = [IO.File]::ReadAllText((Join-Path $mergeRepo 'AGENTS.md'))
        $mergedClaude = [IO.File]::ReadAllText((Join-Path $mergeRepo 'CLAUDE.md'))
        $mergedGemini = [IO.File]::ReadAllText((Join-Path $mergeRepo 'GEMINI.md'))
        Assert-True ($mergedAgents.StartsWith("# User Rules`nKeep user line 1.`n") -and
            $mergedAgents.Contains('<!-- EFES:START -->') -and $mergedAgents.Contains('<!-- EFES:END -->')) 'Merge must insert marker block without altering user AGENTS.md text.'
        Assert-True ($mergedClaude -ceq "User Claude preamble.`n`n@AGENTS.md`n") 'Merge must adopt @AGENTS.md with a single blank line without altering user CLAUDE.md text.'
        Assert-True ($mergedGemini -ceq "User Gemini preamble.`n`nRead and follow [AGENTS.md](./AGENTS.md).`n") 'Merge must adopt pointer with a single blank line without altering user GEMINI.md text.'
        Assert-True (([IO.File]::ReadAllText((Join-Path $mergeRepo '.agents/skills/ponytail/SKILL.md'))) -ceq 'Local custom ponytail') 'Merge must preserve locally modified skill.'
        Assert-True (([IO.File]::ReadAllText((Join-Path $mergeRepo 'docs/memory/context.md'))) -ceq 'Existing context.') 'Merge must preserve docs/memory/context.md.'

        $mergeRepeat = & $apply -Profile Full -Path $mergeRepo -Goal 'Merge test' -ResolveConflicts Merge
        Assert-True ($mergeRepeat.Added.Count -eq 0 -and $mergeRepeat.Updated.Count -eq 0 -and
            ($mergeRepeat.Preserved -contains 'AGENTS.md') -and ($mergeRepeat.Preserved -contains 'CLAUDE.md') -and
            ($mergeRepeat.Preserved -contains 'GEMINI.md') -and ($mergeRepeat.Preserved -contains '.gitignore')) 'Merge repeat run must be idempotent.'

        # Mutate ONLY inside the marker block and add user footer -> Merge updates only inside markers
        $staleMarkerAgents = "# User Rules`nKeep user line 1.`n`n<!-- EFES:START -->`nOLD EFES CONTENT`n<!-- EFES:END -->`n`n# User Footer`nKeep footer.`n"
        [IO.File]::WriteAllText((Join-Path $mergeRepo 'AGENTS.md'), $staleMarkerAgents, [Text.UTF8Encoding]::new($false))
        $markerRefresh = & $apply -Profile Full -Path $mergeRepo -Goal 'Merge test' -ResolveConflicts Merge
        $refreshedAgents = [IO.File]::ReadAllText((Join-Path $mergeRepo 'AGENTS.md'))
        Assert-True (($markerRefresh.Updated -contains 'AGENTS.md') -and
            $refreshedAgents.StartsWith("# User Rules`nKeep user line 1.`n") -and
            $refreshedAgents.EndsWith("# User Footer`nKeep footer.`n") -and
            -not $refreshedAgents.Contains('OLD EFES CONTENT')) 'Merge must refresh only content inside marker tags.'
        Write-Output 'PASS -ResolveConflicts Merge marker-block insert, stale update, and preservation'

        # -ResolveConflicts Overwrite + Restore-Efes.ps1 rollback (including empty created dirs & memory protection)
        $owRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'resolve-overwrite')).FullName
        [IO.File]::WriteAllText((Join-Path $owRepo 'AGENTS.md'), 'Custom AGENTS before overwrite', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $owRepo 'CLAUDE.md'), 'Custom CLAUDE before overwrite', [Text.UTF8Encoding]::new($false))
        $null = [IO.Directory]::CreateDirectory((Join-Path $owRepo 'docs/memory'))
        [IO.File]::WriteAllText((Join-Path $owRepo 'docs/memory/context.md'), 'Keep context!', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $owRepo 'docs/memory/progress.md'), 'Keep progress!', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $owRepo 'docs/memory/decisions.md'), 'Keep decisions!', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $owRepo 'docs/memory/project.json'), "{`"schemaVersion`":1,`"intent`":`"commercial_product`",`"founder`":{`"enabled`":true,`"domain`":null}}`n", [Text.UTF8Encoding]::new($false))
        $null = [IO.Directory]::CreateDirectory((Join-Path $owRepo '.agents/skills/ponytail'))
        [IO.File]::WriteAllText((Join-Path $owRepo '.agents/skills/ponytail/SKILL.md'), 'Custom ponytail before overwrite', [Text.UTF8Encoding]::new($false))
        [IO.File]::WriteAllText((Join-Path $owRepo '.agents/skills/ponytail/extra-user.txt'), 'Extra file before overwrite', [Text.UTF8Encoding]::new($false))
        $owExtraDir = Join-Path $owRepo '.agents/skills/ponytail/extra-sub/nested'
        $null = [IO.Directory]::CreateDirectory($owExtraDir)
        [IO.File]::WriteAllText((Join-Path $owExtraDir 'orphan.txt'), 'Nested orphan', [Text.UTF8Encoding]::new($false))

        $owRes = & $apply -Profile Full -Path $owRepo -Goal 'Overwrite test' -ResolveConflicts Overwrite
        Assert-True ($owRes.Status -eq 'ok' -and $owRes.Conflicts.Count -eq 0 -and $owRes.Transaction.Backup -and
            ($owRes.Updated -contains 'AGENTS.md') -and ($owRes.Updated -contains 'CLAUDE.md') -and
            ($owRes.Updated -contains '.agents/skills/ponytail')) 'Overwrite must replace conflicting rules/skills cleanly with backup.'
        Assert-True (-not [IO.File]::Exists((Join-Path $owRepo '.agents/skills/ponytail/extra-user.txt'))) 'Overwrite must remove extra files inside overwritten managed skill.'
        Assert-True (-not [IO.Directory]::Exists((Join-Path $owRepo '.agents/skills/ponytail/extra-sub')) -and
            [IO.Directory]::Exists((Join-Path $owRepo '.agents/skills/ponytail'))) 'Overwrite must prune empty extra subdirectories without removing the skill folder.'
        Assert-True (([IO.File]::ReadAllText((Join-Path $owRepo 'docs/memory/context.md'))) -ceq 'Keep context!' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo 'docs/memory/progress.md'))) -ceq 'Keep progress!' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo 'docs/memory/decisions.md'))) -ceq 'Keep decisions!' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo 'docs/memory/project.json'))) -match 'commercial_product') 'Overwrite must NEVER overwrite docs/memory/*.'
        $owRepeat = & $apply -Profile Full -Path $owRepo -Goal 'Overwrite test' -ResolveConflicts Overwrite
        Assert-True ($owRepeat.Added.Count -eq 0 -and $owRepeat.Updated.Count -eq 0 -and $owRepeat.Conflicts.Count -eq 0) 'Overwrite repeat run must be idempotent.'
        $restoredOw = & (Join-Path $source 'scripts/Restore-Efes.ps1') -Path $owRepo -Backup $owRes.Transaction.Backup -Apply
        Assert-True ($restoredOw.Applied -and
            ([IO.File]::ReadAllText((Join-Path $owRepo 'AGENTS.md'))) -ceq 'Custom AGENTS before overwrite' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo 'CLAUDE.md'))) -ceq 'Custom CLAUDE before overwrite' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo '.agents/skills/ponytail/SKILL.md'))) -ceq 'Custom ponytail before overwrite' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo '.agents/skills/ponytail/extra-user.txt'))) -ceq 'Extra file before overwrite' -and
            ([IO.File]::ReadAllText((Join-Path $owRepo '.agents/skills/ponytail/extra-sub/nested/orphan.txt'))) -ceq 'Nested orphan' -and
            -not (Test-Path -LiteralPath (Join-Path $owRepo 'docs/efes')) -and
            -not (Test-Path -LiteralPath (Join-Path $owRepo '.agents/skills/grilling'))) 'Restore-Efes.ps1 must revert Overwrite changes and prune empty created directories.'

        # Overwrite + Restore when 0 new directories are created (verifies empty createdDirectories serializes as JSON array [], not {} or null)
        $owNoDir = (New-Item -ItemType Directory -Path (Join-Path $root 'resolve-overwrite-nodirs')).FullName
        $null = & $apply -Profile Full -Path $owNoDir -Goal 'Seed baseline' -ResolveConflicts Merge
        [IO.File]::WriteAllText((Join-Path $owNoDir 'AGENTS.md'), 'Custom AGENTS on existing layout', [Text.UTF8Encoding]::new($false))
        $owNoDirRes = & $apply -Profile Full -Path $owNoDir -Goal 'Seed baseline' -ResolveConflicts Overwrite
        Assert-True ($owNoDirRes.Status -eq 'ok' -and $owNoDirRes.Transaction.Backup -and ($owNoDirRes.Updated -contains 'AGENTS.md')) 'Overwrite on existing layout must succeed with backup.'
        $owNoDirJson = [IO.File]::ReadAllText((Join-Path $owNoDirRes.Transaction.Backup 'recovery.json')) | ConvertFrom-Json
        Assert-True ($owNoDirJson.createdDirectories -is [array] -and $owNoDirJson.createdDirectories.Count -eq 0 -and $owNoDirJson.items -is [array]) 'recovery.json must serialize empty createdDirectories and items as JSON arrays.'
        $restoredNoDir = & (Join-Path $source 'scripts/Restore-Efes.ps1') -Path $owNoDir -Backup $owNoDirRes.Transaction.Backup -Apply
        Assert-True ($restoredNoDir.Applied -and ([IO.File]::ReadAllText((Join-Path $owNoDir 'AGENTS.md'))) -ceq 'Custom AGENTS on existing layout') 'Restore-Efes.ps1 must revert Overwrite even when 0 new directories were created.'
        Write-Output 'PASS -ResolveConflicts Overwrite, memory protection, repeat idempotency, and Restore-Efes.ps1 rollback'

        # Checkpoint.ps1 BOM-free UTF-8
        $cpBomRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'cp-bom')).FullName
        [IO.File]::WriteAllText((Join-Path $cpBomRepo 'AGENTS.md'), 'rules', [Text.UTF8Encoding]::new($false))
        $cpScript = Join-Path $source 'skills/smart-routing/Checkpoint.ps1'
        & $cpScript -Path $cpBomRepo -Action Save -Task bomcheck -Next 'Verify UTF-8 without BOM' -Files AGENTS.md
        $cpJsonFile = Get-ChildItem -LiteralPath (Join-Path $cpBomRepo 'docs/memory/checkpoints/.state') -Recurse -Filter 'bomcheck.json' | Select-Object -First 1
        Assert-True ($null -ne $cpJsonFile) 'Checkpoint.ps1 must write bomcheck.json.'
        $cpBytes = [IO.File]::ReadAllBytes($cpJsonFile.FullName)
        Assert-True (-not ($cpBytes.Length -ge 3 -and $cpBytes[0] -eq 0xEF -and $cpBytes[1] -eq 0xBB -and $cpBytes[2] -eq 0xBF)) 'Checkpoint.ps1 must write UTF-8 without BOM.'
        & $cpScript -Path $cpBomRepo -Action Finish -Task bomcheck
        Write-Output 'PASS Checkpoint.ps1 writes BOM-free UTF-8'

    }
    }

    if ($Scope -in @('Safety','All')) {
        $env:PATH=$originalPath
        & (Join-Path $PSScriptRoot 'Test-EfesContinuity.ps1')
        & (Join-Path $PSScriptRoot 'Test-Portable.ps1')
        & (Join-Path $PSScriptRoot 'Test-InterruptedPlan.ps1')
    }
    if ($WithEfesMap -or $Scope -eq 'EfesMap') {
        $env:PATH = $originalPath
        & cargo test --locked --release --manifest-path (Join-Path $source 'tools/efesmap/Cargo.toml')
        if ($LASTEXITCODE) { throw 'Native map regression' }
        & (Join-Path $PSScriptRoot 'Test-Advice.ps1')
    }
    $global:LASTEXITCODE = 0
} finally {
    $env:PATH = $originalPath
    $env:TEMP = $originalTemp
    $env:TMP = $originalTmp
    $resolved = (Resolve-Path -LiteralPath $root).ProviderPath
    if ($resolved -eq $root -and (Split-Path -Leaf $resolved) -like 'efes-test-*') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
