param(
    [switch] $WithGraphify,
    [ValidateSet('All', 'Core', 'Bootstrap', 'BootstrapRegression', 'Design', 'Founder', 'Update', 'Upgrades', 'Rules', 'Safety', 'Graphify')]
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
    $selection = [regex]::Match($routingText, '(?ms)^## Project skill selection\r?\n(.+?)^## Design and validation').Groups[1].Value
    Assert-True ($selection -match 'Head Ants owns selection' -and $selection -match 'native discovery or local frontmatter' -and
        $selection -match 'docs/memory/context.md' -and $selection -match 'Reuse it on resume' -and
        $selection -match 'task may need a skill outside the list' -and
        $selection -match '\*\*Required\*\*' -and $selection -match '\*\*On demand\*\*' -and $selection -match '\*\*Skipped\*\*' -and
        $selection -match 'excludedComponents.*policyExcludedComponents') 'The installed policy must distinguish required guidance from task-selected bodies and honor existing exclusions.'
    Assert-True ($routingText -match 'Astra or Sol' -and $routingText -match 'Terra.*high reasoning' -and $routingText -match 'fork_turns="none"') 'Require verified Terra intake with a narrow worker context.'
    Assert-True ($routingText -match 'before triage' -and $routingText -match 'even for a single page' -and $routingText -match 'Never use Astra or Sol for the first read' -and $routingText -match 'defer the affected reading') 'Document intake must override small-task and failure fallbacks.'
    Assert-True ($routingText -match 'page, section, slide or cell' -and $routingText -match 'uncertainties' -and $routingText -match 'After handoff') 'Require a cited handoff before analysis.'
    Assert-True ($routingText -match 'design-chief') 'The default router must send design work to Design Chief.'
    Assert-True ($routingText -match '## Head Ants & Ants \(main EFES task solver\)' -and $routingText -notmatch '## Opt-in Ants collaboration') 'Smart Routing must expose one unified Head Ants & Ants main-solver section without split-brain opt-in duplication.'
    Assert-True ($routingText -match 'Head Ants' -and $routingText -match '\bAnts\b' -and $routingText -match 'at most 2 active Ants' -and $routingText -match 'max_depth = 1' -and $routingText -match 'never auto-upgrade, reroute, or substitute' -and $routingText -match 'Contract freeze' -and $routingText -match 'post-Ant scope audit' -and $routingText -match 'at most 1 escalation per subtask' -and $routingText -match 'Reported-until-Verified' -and $routingText -notmatch '\b(?:gpt|claude|gemini)-[0-9]') 'Main-solver Ants routing must preserve the ownership, coordination, and verification gates without pinning a model.'
    Assert-True ($routingText -match 'effective model, reasoning level, and input support.*non-sensitive sample' -and $routingText -match 'Other lead models.*bounded PDF') 'Keep the sample check and the bounded PDF route for other leads.'
    & (Join-Path $PSScriptRoot 'Test-SmartOffice.ps1') -Project $fresh
    $wrapText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/wrap-session/SKILL.md'))
    Assert-True ($wrapText -match 'schema_version' -and $wrapText -match 'docs/memory/checkpoints') 'Fresh wrap-session must define versioned local task checkpoints.'
    $navText = [IO.File]::ReadAllText((Join-Path $fresh '.agents/skills/efficient-codebase-navigation/SKILL.md'))
    Assert-True ($navText -match 'bounded line ranges' -and $navText -match 'stale' -and $navText -match 'node_modules/') 'Fresh efficient-codebase-navigation skill must cover bounded reads, stale fallback, and exclusions.'
    $freshIgnore = [IO.File]::ReadAllText((Join-Path $fresh '.gitignore'))
    Assert-True ($freshIgnore -match '/docs/memory/checkpoints/') 'Fresh .gitignore must exclude local task checkpoints.'
    $rules = Get-Content -LiteralPath (Join-Path $fresh 'AGENTS.md') -Raw
    Assert-True ($rules -match 'smart-routing' -and $rules -match 'wrap-session') 'A fresh project must explicitly load routing and handoff skills.'
    Assert-True ($rules -match 'Head Ants' -and $rules -match '\bAnts\b' -and $rules -match "owner's exact model" -and $rules -match 'every project command.*Smart Office Intake' -and $rules -match 'Astra or Sol.*Terra.*first.*defer') 'Fresh instructions must route document intake to Terra before the selected lead.'
    Assert-True ($rules -notmatch 'gpt-[0-9]') 'Portable project rules must not pin a model generation.'
    $reference = Join-Path $fresh '.claude/skills/using-superpowers/references/antigravity-tools.md'
    Assert-True (Test-Path -LiteralPath $reference) 'A Superpowers bundle lost a reference.'
    $contextWithShortlist = $context + "`n## Optional skills`n`n- webapp-testing if a browser interface is added.`n"
    [IO.File]::WriteAllText((Join-Path $fresh 'docs/memory/context.md'), $contextWithShortlist)
    $again = & $apply -Path $fresh -Goal 'A new goal must not replace the handoff.'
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
    $null = & $apply -Path $commercialRepo -Goal 'CMM metrology assistant.' -ProjectIntent commercial_product
    $cmmJsonPath = Join-Path $commercialRepo 'docs/memory/project.json'
    $cmmJsonBefore = [IO.File]::ReadAllText($cmmJsonPath)
    $cmmParsed = $cmmJsonBefore | ConvertFrom-Json
    Assert-True ($cmmParsed.intent -eq 'commercial_product' -and $null -eq $cmmParsed.founder.enabled) 'Apply-Efes -ProjectIntent commercial_product must record commercial_product.'
    $cmmRepeat = & $apply -Path $commercialRepo -Goal 'New goal' -ProjectIntent personal_internal
    Assert-True ($cmmRepeat.Preserved -contains 'docs/memory/project.json' -and ([IO.File]::ReadAllText($cmmJsonPath) -ceq $cmmJsonBefore)) 'Repeat setup must preserve existing docs/memory/project.json.'

    $optOutRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'ekiptv-optout')).FullName
    $null = & $apply -Path $optOutRepo -Goal 'EKIptv player.' -ProjectIntent external_user_product -DisableFounder
    $optOutParsed = [IO.File]::ReadAllText((Join-Path $optOutRepo 'docs/memory/project.json')) | ConvertFrom-Json
    Assert-True ($optOutParsed.intent -eq 'external_user_product' -and $optOutParsed.founder.enabled -eq $false) 'Apply-Efes -DisableFounder must set founder.enabled to false.'

    # Upgrade from pre-Founder smart-routing and AGENTS.md
    $founderUpgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'founder-upgrade')).FullName
    $null = [IO.Directory]::CreateDirectory((Join-Path $founderUpgrade '.agents/skills/smart-routing'))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-founder.md') -Destination (Join-Path $founderUpgrade 'AGENTS.md')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-founder.md') -Destination (Join-Path $founderUpgrade '.agents/skills/smart-routing/SKILL.md')
    Copy-Item -LiteralPath (Join-Path $source 'skills/smart-routing/design-routes.json') -Destination (Join-Path $founderUpgrade '.agents/skills/smart-routing/design-routes.json')
    $founderUpgradeRes = & $apply -Path $founderUpgrade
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
        $pin = @{ Path = $pinnedHost; Offline = $true; Ref = 'v1.0.0'; ExpectedCommit = $pinnedCommit }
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
        $cleanInit = & $apply -Path $hostClean -Goal 'CMM product.' -ProjectIntent commercial_product -UpstreamUrl $upRepo -Ref v1.0.0 -ExcludeComponents @('skill:remotion-best-practices')
        Assert-True ($cleanInit.Status -eq 'ok' -and $cleanInit.Source.Version -eq '1.0.0') "Clean install must pin v1.0.0. $($cleanInit.Error)"
        Assert-True ($cleanInit.Source.Provenance -eq 'unverified' -and $cleanInit.UpdatePlan.ComponentIdentities.Count -eq 0) 'A legacy release label without an approved commit must remain unverified.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $hostClean '.agents/skills/remotion-best-practices'))) 'Excluded component must not be installed.'
        $man1 = Read-EfesHostManifest $hostClean
        Assert-True ($man1.schemaVersion -eq 1 -and $man1.upstream.version -eq '1.0.0' -and $man1.profile.projectIntent -eq 'commercial_product' -and ($man1.profile.excludedComponents -contains 'skill:remotion-best-practices')) 'Installed manifest must record version, commit, profile, and exclusions.'

        # 2. Current no-op on repeat run
        $manBytesBefore = [IO.File]::ReadAllText((Join-Path $hostClean 'docs/efes/manifest.json'))
        $noopUpd = & $apply -Path $hostClean -UpstreamUrl $upRepo -Ref v1.0.0
        Assert-True ($noopUpd.Added.Count -eq 0 -and $noopUpd.Updated.Count -eq 0 -and $noopUpd.Conflicts.Count -eq 0 -and ([IO.File]::ReadAllText((Join-Path $hostClean 'docs/efes/manifest.json')) -ceq $manBytesBefore)) 'Repeat run on current release must be a strict no-op.'

        # 3. Customize starter-check/SKILL.md, then DryRun & Apply -Channel stable (must resolve v1.1.0, skip v2.0.0-alpha.1, update grilling, preserve starter-check, keep exclusion & commercial_product)
        $customStarter = Join-Path $hostClean '.agents/skills/starter-check/SKILL.md'
        [IO.File]::WriteAllText($customStarter, '# Custom local starter-check', $utf8NoBom)
        $dryRes = & $apply -Path $hostClean -UpstreamUrl $upRepo -Channel stable -DryRun
        Assert-True ($dryRes.Mode -eq 'Plan' -and $dryRes.Source.Version -eq '1.1.0' -and $dryRes.Added.Count -eq 0 -and $dryRes.Updated.Count -eq 0) 'DryRun must resolve v1.1.0 and make zero writes.'
        $dryGrill = $dryRes.UpdatePlan.Items | Where-Object Id -eq 'skill:grilling'
        $dryCustom = $dryRes.UpdatePlan.Items | Where-Object Id -eq 'skill:starter-check'
        $dryExcl = $dryRes.UpdatePlan.Items | Where-Object Id -eq 'skill:remotion-best-practices'
        Assert-True ($dryGrill.State -eq 'outdated' -and $dryCustom.State -eq 'locally_modified' -and $dryExcl.State -eq 'excluded') 'DryRun plan must classify outdated, locally_modified, and excluded accurately.'

        $applyUpd = & $apply -Path $hostClean -UpstreamUrl $upRepo -Channel stable
        Assert-True ($applyUpd.Status -eq 'ok' -and $applyUpd.Source.Version -eq '1.1.0') 'Stable channel update must apply v1.1.0.'
        Assert-True (($applyUpd.Updated -contains '.agents/skills/grilling') -and ([IO.File]::ReadAllText((Join-Path $hostClean '.agents/skills/grilling/SKILL.md')) -match 'v1\.1\.0 update')) 'Unmodified outdated skill must auto-update.'
        Assert-True (($applyUpd.Conflicts -contains '.agents/skills/starter-check') -and ([IO.File]::ReadAllText($customStarter) -ceq '# Custom local starter-check')) 'Locally modified managed skill must be preserved byte-for-byte.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $hostClean '.agents/skills/remotion-best-practices'))) 'Excluded component must remain excluded after update.'
        $projAfter = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $hostClean 'docs/memory/project.json')))
        Assert-True ($projAfter.intent -eq 'commercial_product') 'Founder/project profile must survive updates.'

        # 4. Incompatible release on -Channel main (v3.0.0 requires schema 99) -> blocked cleanly
        $incompat = & $apply -Path $hostClean -UpstreamUrl $upRepo -Channel main
        Assert-True ($incompat.Status -eq 'incompatible' -and $incompat.Added.Count -eq 0 -and $incompat.Updated.Count -eq 0) 'Incompatible release must block without writing.'

        # 5. Offline / unreachable upstream -> error without touching working install
        $offline = & $apply -Path $hostClean -UpstreamUrl 'file:///Z:/nonexistent-efes-upstream-repo' -Channel stable
        Assert-True ($offline.Status -eq 'error' -and $offline.Error -match 'Could not reach' -and ([IO.File]::ReadAllText($customStarter) -ceq '# Custom local starter-check')) 'Offline upstream must fail cleanly and retain working install.'

        # 6. Pre-existing project without EFES + partial legacy install without manifest
        $preExist = (New-Item -ItemType Directory -Path (Join-Path $root 'upd-preexist')).FullName
        & git -C $preExist init -q
        & git -C $preExist config user.name 'Host Dev'
        & git -C $preExist config user.email 'host@example.invalid'
        [IO.File]::WriteAllText((Join-Path $preExist 'app.py'), "print('host')`n", $utf8NoBom)
        [IO.File]::WriteAllText((Join-Path $preExist 'AGENTS.md'), "# Host custom rules`nKeep host app.`n", $utf8NoBom)
        & git -C $preExist add -A
        & git -C $preExist commit -q -m 'host initial'
        $hostHeadBefore = (& git -C $preExist rev-parse HEAD).Trim()
        $prePlan = & $apply -Path $preExist -Mode Check
        $preAgents = $prePlan.UpdatePlan.Items | Where-Object Id -eq 'instructions:AGENTS.md'
        Assert-True ($preAgents.State -eq 'unknown') 'Unrecognized host AGENTS.md without manifest must be classified unknown.'
        $preApplied = & $apply -Path $preExist -Goal 'Adopt EFES.'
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
            try { $null = & $apply -Path $hostClean -Mode $mode } catch { $recoveryBlocked = $_.Exception.Message -match 'interrupted.*-Mode Apply' }
            Assert-True ($recoveryBlocked -and [IO.File]::Exists($txTest.JournalPath) -and ([IO.File]::ReadAllText((Join-Path $hostClean $targetFile)) -ceq 'CORRUPTED MID-UPDATE')) "$mode must leave interrupted update files untouched."
        }
        $afterCrash = & $apply -Path $hostClean -UpstreamUrl $upRepo -Ref v1.1.0
        Assert-True ($afterCrash.Transaction.Recovered -and ([IO.File]::ReadAllText((Join-Path $hostClean $targetFile)) -ceq $origContext) -and
            -not [IO.File]::Exists((Join-Path $hostClean "$partialDir/half-written.txt")) -and
            [IO.File]::ReadAllText((Join-Path $hostClean "$partialDir/user.txt")) -ceq 'user file added after interruption') 'Recovery must restore journaled files and preserve unrelated files added after interruption.'

        $blockedHost = (New-Item -ItemType Directory -Path (Join-Path $root 'upd-blocked')).FullName
        $null = & $apply -Path $blockedHost -UpstreamUrl $upRepo -Ref v1.0.0
        $blockedLayout = Join-Path $blockedHost '.agents/skills/grilling'
        $entryBefore = Get-FileHash -LiteralPath (Join-Path $blockedLayout 'SKILL.md')
        $blockedPath = Join-Path $blockedLayout 'references/new.md'
        $null = [IO.Directory]::CreateDirectory($blockedPath)
        $blockedCompanion = & $apply -Path $blockedHost -UpstreamUrl $upRepo -Ref v1.1.0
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
        try { $null = & $apply -Path $hostClean } catch { $failedRecovery = $_.Exception.Message -match 'recovery|Incompatible path' }
        Assert-True ($failedRecovery -and [IO.File]::Exists($backup) -and [IO.File]::Exists($failedTx.JournalPath)) 'A blocked recovery must retain the journal and original bytes.'
        [IO.Directory]::Delete((Join-Path $hostClean $targetFile))
        $retriedRecovery = & $apply -Path $hostClean -UpstreamUrl $upRepo -Ref v1.1.0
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
        $freshRetry = & $apply -Path $freshCrash
        Assert-True ($freshRetry.Transaction.Recovered -and ($freshRetry.Added -contains $newSkill) -and $freshRetry.Conflicts.Count -eq 0) 'Recovery must allow an interrupted fresh skill to be reinstalled.'

        $manifestPath = Join-Path $hostClean 'docs/efes/manifest.json'
        $storedManifest = [IO.File]::ReadAllText($manifestPath)
        [IO.File]::WriteAllText($manifestPath, '{')
        $brokenManifest = $false
        try { $null = & $apply -Path $hostClean } catch { $brokenManifest = $_.Exception.Message -match 'Invalid Efes manifest' }
        Assert-True ($brokenManifest -and ([IO.File]::ReadAllText($manifestPath) -ceq '{')) 'A damaged manifest must be preserved.'
        [IO.File]::WriteAllText($manifestPath, $storedManifest)

        $badJournal = Start-EfesTransaction $hostClean
        Backup-EfesTxFile $badJournal $hostClean $targetFile
        [IO.File]::WriteAllText($badJournal.JournalPath, '{')
        $malformedRecovery = $false
        try { $null = & $apply -Path $hostClean } catch { $malformedRecovery = $_.Exception.Message -match 'journal' }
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

    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-ants.md') -Destination $priorRouter -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-ants.md') -Destination (Join-Path $advisorUpgrade 'AGENTS.md') -Force
    $antsUpgrade = & $apply -Path $advisorUpgrade
    Assert-True (($antsUpgrade.Updated -contains '.agents/skills/smart-routing') -and ($antsUpgrade.Updated -contains 'AGENTS.md')) 'Upgrade pre-Ants stock smart-routing and AGENTS.md to the main-solver bundle.'
    $actualAntsRouter = (Get-FileHash -LiteralPath (Join-Path $advisorUpgrade '.agents/skills/smart-routing/SKILL.md')).Hash
    $expectedAntsRouter = (Get-FileHash -LiteralPath (Join-Path $fresh '.agents/skills/smart-routing/SKILL.md')).Hash
    Assert-True ($actualAntsRouter -eq $expectedAntsRouter) 'Upgraded pre-Ants smart-routing must match a fresh install.'
    $actualAntsRules = (Get-FileHash -LiteralPath (Join-Path $advisorUpgrade 'AGENTS.md')).Hash
    $expectedAntsRules = (Get-FileHash -LiteralPath (Join-Path $fresh 'AGENTS.md')).Hash
    Assert-True ($actualAntsRules -eq $expectedAntsRules) 'Upgraded pre-Ants AGENTS.md must match a fresh install.'
    Assert-True (([IO.File]::ReadAllText($customAdvisor)) -ceq 'Existing frontend guidance.') 'Ants routing upgrade must preserve custom advisor content.'
    Write-Output 'PASS main-solver Ants routing upgrades previous stock smart-routing and AGENTS.md'

    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-verified-pdf.md') -Destination $priorRouter -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-verified-pdf.md') -Destination (Join-Path $advisorUpgrade 'AGENTS.md') -Force
    $pdfRoutingUpgrade = & $apply -Path $advisorUpgrade
    foreach ($path in @('AGENTS.md', '.agents/skills/smart-routing')) {
        Assert-True ($pdfRoutingUpgrade.Updated -contains $path) "Recognize and update the previous stock PDF routing component: $path."
    }
    Assert-True ((Get-FileHash -LiteralPath $priorRouter).Hash -eq $expectedAntsRouter) 'Upgraded PDF routing must match a fresh install.'
    Assert-True (([IO.File]::ReadAllText($customAdvisor)) -ceq 'Existing frontend guidance.') 'PDF routing upgrades must preserve custom advisor content.'
    Write-Output 'PASS verified PDF routing upgrades previous stock instructions and skill'

    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-terra.md') -Destination $priorRouter -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-terra.md') -Destination (Join-Path $advisorUpgrade 'AGENTS.md') -Force
    $terraUpgrade = & $apply -Path $advisorUpgrade
    Assert-True ($terraUpgrade.Updated -contains '.agents/skills/smart-routing' -and $terraUpgrade.Updated -contains 'AGENTS.md') 'Upgrade the previous stock instructions and router together.'
    Assert-True ((Get-FileHash $priorRouter).Hash -eq $expectedAntsRouter -and (Get-FileHash (Join-Path $advisorUpgrade 'AGENTS.md')).Hash -eq $expectedAntsRules) 'Terra upgrade must match a fresh install.'
    Write-Output 'PASS Terra document intake upgrades previous stock rules and skill'

    Copy-Item (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-office.md') $priorRouter -Force
    Copy-Item (Join-Path $PSScriptRoot 'fixtures/project-rules-before-office.md') (Join-Path $advisorUpgrade 'AGENTS.md') -Force
    [IO.File]::Delete((Join-Path (Split-Path $priorRouter) 'office-routes.json'))
    $officeUpgrade = & $apply -Path $advisorUpgrade
    Assert-True ($officeUpgrade.Updated -contains '.agents/skills/smart-routing' -and $officeUpgrade.Updated -contains 'AGENTS.md') 'Upgrade Terra stock to Smart Office.'
    Assert-True ((Get-FileHash $priorRouter).Hash -eq $expectedAntsRouter -and (Get-FileHash (Join-Path $advisorUpgrade 'AGENTS.md')).Hash -eq $expectedAntsRules) 'Office upgrade must match fresh rules and routing.'
    & (Join-Path $PSScriptRoot 'Test-SmartOffice.ps1') -Project $advisorUpgrade
    $officeAgain = & $apply -Path $advisorUpgrade
    Assert-True ($officeAgain.Updated.Count -eq 0 -and $officeAgain.Added.Count -eq 0 -and [IO.File]::ReadAllText($customAdvisor) -ceq 'Existing frontend guidance.') 'Second upgrade must preserve custom work without writes.'

    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/smart-routing-before-skill-selection.md') -Destination $priorRouter -Force
    $selectionUpgrade = & $apply -Path $advisorUpgrade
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
    $withoutMap = & $apply -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($withoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'material UI' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade the exact old routing rule without enabling an unavailable map helper.'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/project-rules-before-worker-minimum.md') -Destination $noMapRules -Force
    $olderWithoutMap = & $apply -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($olderWithoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'standalone design review' -and
        $guidance -notmatch 'Query-CodeMap\.ps1') 'Upgrade any recognized stock rules when map helpers are unavailable.'
    $preAntsNoMap = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'fixtures/project-rules-before-ants.md'))
    $preAntsQuery = $preAntsNoMap -split '\r?\n' | Where-Object { $_ -like 'At the start of every coding task,*' }
    [IO.File]::WriteAllText($noMapRules, $preAntsNoMap.Replace($preAntsQuery, '').TrimEnd() + [Environment]::NewLine)
    $antsWithoutMap = & $apply -Path $blockedMapUpgrade
    $guidance = [IO.File]::ReadAllText($noMapRules)
    Assert-True (($antsWithoutMap.Updated -contains 'AGENTS.md') -and $guidance -match 'Head Ants' -and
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

    $codeMapUpgrade = (New-Item -ItemType Directory -Path (Join-Path $root 'codemap-upgrade')).FullName
    foreach ($layout in @('.agents/skills/efes-code-map', '.claude/skills/efes-code-map')) {
        $dir = Join-Path $codeMapUpgrade $layout
        $null = [IO.Directory]::CreateDirectory($dir)
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/efes-code-map-before-incremental-SKILL.md') -Destination (Join-Path $dir 'SKILL.md')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/efes-code-map-before-incremental-GraphifyCli.ps1') -Destination (Join-Path $dir 'GraphifyCli.ps1')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures/efes-code-map-before-incremental-Query-CodeMap.ps1') -Destination (Join-Path $dir 'Query-CodeMap.ps1')
    }
    $customQueryPath = Join-Path $codeMapUpgrade '.claude/skills/efes-code-map/Query-CodeMap.ps1'
    [IO.File]::WriteAllText($customQueryPath, '# Project-customized query helper')
    $cmUp = & $apply -Path $codeMapUpgrade
    Assert-True (($cmUp.Updated -contains '.agents/skills/efes-code-map') -and (Test-Path -LiteralPath (Join-Path $codeMapUpgrade '.agents/skills/efes-code-map/Update-CodeMap.ps1') -PathType Leaf)) 'Stock prior efes-code-map bundle must upgrade cleanly and add Update-CodeMap.ps1.'
    Assert-True (($cmUp.Conflicts -contains '.claude/skills/efes-code-map') -and [IO.File]::ReadAllText($customQueryPath) -ceq '# Project-customized query helper') 'Customized efes-code-map companion script must be preserved as a conflict.'
    Write-Output 'PASS Design Chief, navigation, wrap-session, and code-map upgrade preserves customized workflows'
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

        # Offline incremental index unit checks (content hashes, renames, exclusions, config hash, interrupted swap recovery)
        $incUnit = (New-Item -ItemType Directory -Path (Join-Path $root 'inc-unit')).FullName
        [IO.File]::WriteAllText((Join-Path $incUnit 'a.py'), "def a():`n    return 1`n")
        [IO.File]::WriteAllText((Join-Path $incUnit 'b.py'), "def b():`n    return 2`n")
        [IO.File]::WriteAllText((Join-Path $incUnit '.env'), "SECRET=1`n")
        [IO.File]::WriteAllText((Join-Path $incUnit 'priv.key'), "PRIVATE`n")
        $null = [IO.Directory]::CreateDirectory((Join-Path $incUnit 'node_modules'))
        [IO.File]::WriteAllText((Join-Path $incUnit 'node_modules/pkg.js'), "export const x = 1;`n")
        $null = [IO.Directory]::CreateDirectory((Join-Path $incUnit 'dist'))
        [IO.File]::WriteAllText((Join-Path $incUnit 'dist/out.js'), "console.log(1);`n")
        $snap1 = Get-EfesIndexSnapshot $incUnit
        Assert-True ($snap1.Count -eq 2 -and $snap1.Contains('a.py') -and $snap1.Contains('b.py')) 'Snapshot must include code files and exclude secrets and generated directories.'
        $cfg1 = Get-EfesIndexConfigHash $incUnit
        [IO.File]::WriteAllText((Join-Path $incUnit '.graphifyignore'), "custom_gen/`n")
        $cfg2 = Get-EfesIndexConfigHash $incUnit
        Assert-True ($cfg1 -cne $cfg2) 'Changing .graphifyignore must change the index config hash.'
        # Touch-only mtime bump keeps identical content hash
        [IO.File]::SetLastWriteTimeUtc((Join-Path $incUnit 'a.py'), [DateTime]::UtcNow.AddMinutes(2))
        $snapTouch = Get-EfesIndexSnapshot $incUnit $snap1
        $diffTouch = Compare-EfesIndexSnapshots $snap1 $snapTouch
        Assert-True (($diffTouch.Added.Count + $diffTouch.Modified.Count + $diffTouch.Deleted.Count + $diffTouch.Renamed.Count) -eq 0) 'Touch-only mtime change must not produce content diff.'
        # Add + modify + rename + delete
        [IO.File]::WriteAllText((Join-Path $incUnit 'a.py'), "def a():`n    return 99`n")
        [IO.File]::Move((Join-Path $incUnit 'b.py'), (Join-Path $incUnit 'b_renamed.py'))
        [IO.File]::WriteAllText((Join-Path $incUnit 'c.py'), "def c():`n    return 3`n")
        $snap2 = Get-EfesIndexSnapshot $incUnit $snap1
        $diff2 = Compare-EfesIndexSnapshots $snap1 $snap2
        Assert-True ($diff2.Modified -contains 'a.py' -and $diff2.Added -contains 'c.py' -and $diff2.Renamed.Count -eq 1 -and $diff2.Renamed[0].from -eq 'b.py' -and $diff2.Renamed[0].to -eq 'b_renamed.py') 'Snapshot diff must classify modify, add, and content-hash rename.'
        # Interrupted swap recovery
        $stageLeft = Join-Path $incUnit '.efes-map-stage-stale'
        $backupLeft = Join-Path $incUnit '.efes-map-backup-valid'
        $null = [IO.Directory]::CreateDirectory($stageLeft)
        $null = [IO.Directory]::CreateDirectory($backupLeft)
        [IO.File]::WriteAllText((Join-Path $backupLeft '.graphify_root'), '.')
        [IO.File]::WriteAllText((Join-Path $backupLeft 'manifest.json'), '{"a.py":{"mtime":0}}')
        [IO.File]::WriteAllText((Join-Path $backupLeft 'graph.json'), '{"nodes":[{"id":"a"}]}')
        $rep = Repair-EfesInterruptedMapSwap $incUnit
        Assert-True ($rep.Recovered -and -not (Test-Path -LiteralPath $stageLeft) -and -not (Test-Path -LiteralPath $backupLeft) -and (Test-Path -LiteralPath (Join-Path $incUnit 'graphify-out/graph.json') -PathType Leaf)) 'Interrupted swap recovery must restore backup to graphify-out and remove stale staging.'
        Write-Output 'PASS declined, failed, accepted, unavailable Graphify install and offline incremental index checks'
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
        $blockedPlan = & $apply -Path $linked -DryRun
        $blockedSkill = $blockedPlan.UpdatePlan.Items | Where-Object Id -eq 'skill:grilling'
        Assert-True ($blockedSkill.State -eq 'unknown' -and $blockedSkill.Reason -match 'Incompatible path') 'A linked skill parent must be reported as a planning conflict.'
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
        $updateHelper = Join-Path $mapRoot '.agents/skills/efes-code-map/Update-CodeMap.ps1'
        [IO.File]::WriteAllText($src, 'namespace Demo; public class Routes { public string OldRoute() => "old"; public string FreshRoute() => "fresh"; }')
        $incRefresh = & $updateHelper -Path $mapRoot
        Assert-True ($LASTEXITCODE -eq 0 -and $incRefresh.Status -eq 'ready') 'Incremental code-map refresh failed.'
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
        $sourceText = [IO.File]::ReadAllText($src)
        try {
            [IO.File]::SetLastWriteTimeUtc($src, [DateTime]::UtcNow.AddMinutes(1))
            $touchAnswer = & $queryHelper -Path $mapRoot -Query 'FreshRoute'
            Assert-True ($LASTEXITCODE -eq 0 -and $touchAnswer -match 'FreshRoute') 'Touch-only mtime bump without content change must stay fresh.'
            [IO.File]::WriteAllText($src, $sourceText + ' // edited')
            $staleAnswer = & $queryHelper -Path $mapRoot -Query 'FreshRoute'
            Assert-True ($LASTEXITCODE -ne 0 -and $staleAnswer -match 'stale') 'A graph should reject a content-changed indexed file.'
        } finally {
            [IO.File]::WriteAllText($src, $sourceText)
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

        # End-to-end real Graphify incremental indexing: add/modify/delete/rename equivalence, noop, exclusions, config invalidation, and crash recovery
        $incRepo = (New-Item -ItemType Directory -Path (Join-Path $root 'incremental-real')).FullName
        & git -C $incRepo init -q
        [IO.File]::WriteAllText((Join-Path $incRepo 'alpha.py'), "def alpha_keep():`n    return 1`n")
        [IO.File]::WriteAllText((Join-Path $incRepo 'beta.py'), "from alpha import alpha_keep`n`ndef beta_edit():`n    return alpha_keep() + 1`n")
        [IO.File]::WriteAllText((Join-Path $incRepo 'gamma.py'), "def gamma_delete():`n    return 3`n")
        [IO.File]::WriteAllText((Join-Path $incRepo 'delta.py'), "def delta_rename():`n    return 4`n")
        [IO.File]::WriteAllText((Join-Path $incRepo '.env'), "API_KEY=secret`n")
        [IO.File]::WriteAllText((Join-Path $incRepo 'cert.key'), "KEYDATA`n")
        $null = [IO.Directory]::CreateDirectory((Join-Path $incRepo 'node_modules'))
        [IO.File]::WriteAllText((Join-Path $incRepo 'node_modules/vendor_mod.py'), "def vendor_secret():`n    return 0`n")
        $null = [IO.Directory]::CreateDirectory((Join-Path $incRepo 'dist'))
        [IO.File]::WriteAllText((Join-Path $incRepo 'dist/gen_mod.py'), "def generated_fn():`n    return 0`n")
        $incInit = & $apply -Path $incRepo -Goal 'Incremental test repo.'
        Assert-True ($incInit.Map.Status -eq 'ready') "Initial map build failed: $($incInit.Map.Reason)"

        $incUpdater = Join-Path $incRepo '.agents/skills/efes-code-map/Update-CodeMap.ps1'
        $incQuery = Join-Path $incRepo '.agents/skills/efes-code-map/Query-CodeMap.ps1'
        $initGraphRaw = [IO.File]::ReadAllText((Join-Path $incRepo 'graphify-out/graph.json'))
        Assert-True ($initGraphRaw -notmatch 'API_KEY|cert\.key|vendor_secret|generated_fn') 'Secrets and generated files must never enter graph.json.'

        # No-op fast path
        $noopRes = & $incUpdater -Path $incRepo
        Assert-True ($LASTEXITCODE -eq 0 -and $noopRes.Mode -eq 'noop' -and $noopRes.ReparsedCount -eq 0) 'Unchanged repo must take the noop fast path without reparsing.'

        # Record unchanged file ast_hash before incremental edit
        $manifestBefore = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $incRepo 'graphify-out/manifest.json')))
        $alphaHashBefore = $manifestBefore.'alpha.py'.ast_hash

        # Apply add + modify + delete + rename
        [IO.File]::WriteAllText((Join-Path $incRepo 'beta.py'), "from alpha import alpha_keep`n`ndef beta_edit():`n    return alpha_keep() + 2`n`ndef beta_added_fn():`n    return 22`n")
        [IO.File]::Delete((Join-Path $incRepo 'gamma.py'))
        [IO.File]::Move((Join-Path $incRepo 'delta.py'), (Join-Path $incRepo 'delta_moved.py'))
        [IO.File]::WriteAllText((Join-Path $incRepo 'epsilon.py'), "def epsilon_new():`n    return 5`n")

        $incRes = & $incUpdater -Path $incRepo
        Assert-True ($LASTEXITCODE -eq 0 -and $incRes.Status -eq 'ready' -and $incRes.UnchangedCount -ge 1) 'Incremental update must succeed after add/modify/delete/rename.'
        $manifestAfter = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $incRepo 'graphify-out/manifest.json')))
        Assert-True ($manifestAfter.'alpha.py'.ast_hash -ceq $alphaHashBefore) 'Unchanged alpha.py must retain its cached AST hash.'

        $incGraph = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $incRepo 'graphify-out/graph.json')))
        $incNodes = @($incGraph.nodes | ForEach-Object { "$($_.source_file)|$($_.label)" } | Sort-Object -Unique)
        $incLinks = @($incGraph.links | ForEach-Object { "$($_.source_file)|$($_.relation)" } | Sort-Object)
        Assert-True (($incNodes -join "`n") -notmatch 'gamma\.py|gamma_delete|delta\.py') 'Deleted and old-renamed symbols must disappear from the incremental graph.'
        Assert-True (($incNodes -join "`n") -match 'beta_added_fn' -and ($incNodes -join "`n") -match 'delta_moved\.py' -and ($incNodes -join "`n") -match 'epsilon_new') 'Added, modified, and renamed symbols must appear in the incremental graph.'
        $delQuery = & $incQuery -Path $incRepo -Query 'gamma_delete'
        Assert-True ($LASTEXITCODE -ne 0) 'Querying a deleted symbol must not return a hit.'
        $newQuery = & $incQuery -Path $incRepo -Query 'epsilon_new'
        Assert-True ($LASTEXITCODE -eq 0 -and ($newQuery -join ' ') -match 'epsilon\.py:\d+.*epsilon_new') 'Querying an added symbol must return a verified source reference.'

        # Compare incremental graph against clean -Rebuild
        $rebRes = & $incUpdater -Path $incRepo -Rebuild
        Assert-True ($LASTEXITCODE -eq 0 -and $rebRes.Mode -eq 'rebuild') 'Explicit -Rebuild must perform a clean rebuild.'
        $rebGraph = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $incRepo 'graphify-out/graph.json')))
        $rebNodes = @($rebGraph.nodes | ForEach-Object { "$($_.source_file)|$($_.label)" } | Sort-Object -Unique)
        $rebLinks = @($rebGraph.links | ForEach-Object { "$($_.source_file)|$($_.relation)" } | Sort-Object)
        Assert-True ((($incNodes -join "`n") -ceq ($rebNodes -join "`n")) -and (($incLinks -join "`n") -ceq ($rebLinks -join "`n"))) 'Incremental graph nodes and dependency edges must match a clean rebuild.'

        # Config invalidation when .graphifyignore changes
        [IO.File]::AppendAllText((Join-Path $incRepo '.graphifyignore'), "ignored_extra/`n")
        $cfgStale = & $incQuery -Path $incRepo -Query 'epsilon_new'
        Assert-True ($LASTEXITCODE -ne 0 -and $cfgStale -match 'stale') 'Changing .graphifyignore must mark the map stale.'
        $cfgReb = & $incUpdater -Path $incRepo
        Assert-True ($LASTEXITCODE -eq 0 -and $cfgReb.Mode -eq 'rebuild' -and $cfgReb.FallbackReason -eq 'config-hash-changed') 'Config change must trigger automatic clean rebuild.'

        # Interrupted update recovery on live repo
        [IO.Directory]::Move((Join-Path $incRepo 'graphify-out'), (Join-Path $incRepo '.efes-map-backup-crash'))
        $null = [IO.Directory]::CreateDirectory((Join-Path $incRepo '.efes-map-stage-crash'))
        $null = & $incQuery -Path $incRepo -Query 'epsilon_new' -ReadOnly
        Assert-True ($LASTEXITCODE -ne 0 -and -not (Test-Path -LiteralPath (Join-Path $incRepo 'graphify-out')) -and
            (Test-Path -LiteralPath (Join-Path $incRepo '.efes-map-backup-crash')) -and
            (Test-Path -LiteralPath (Join-Path $incRepo '.efes-map-stage-crash'))) 'A read-only readiness query must leave interrupted map files untouched.'
        $recQuery = & $incQuery -Path $incRepo -Query 'epsilon_new'
        Assert-True ($LASTEXITCODE -eq 0 -and ($recQuery -join ' ') -match 'epsilon\.py:\d+.*epsilon_new' -and -not (Test-Path -LiteralPath (Join-Path $incRepo '.efes-map-stage-crash'))) 'Query must recover live map from backup after an interrupted update.'

        $readinessMap = (New-Item -ItemType Directory -Path (Join-Path $root 'Graphify readiness with spaces')).FullName
        [IO.File]::WriteAllLines((Join-Path $readinessMap 'efes_ready_probe.py'), @('def efes_ready_probe():', '    return True'))
        $mapApply = & $apply -Path $readinessMap
        Assert-True ($mapApply.Map.Status -eq 'ready') 'The readiness query fixture requires a local map.'
        . (Join-Path $source 'scripts/EfesReadiness.ps1')
        $graphCapability = Get-EfesGraphifyCapability $readinessMap
        Assert-True ($graphCapability.Status -eq 'PASS' -and $graphCapability.Observed -match '^\d+\.\d+\.\d+$') 'A same-name source file and symbol must pass using an exact graph node ID.'
        Write-Output 'PASS real Graphify incremental equivalence, noop, exclusions, config invalidation, and crash recovery'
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
