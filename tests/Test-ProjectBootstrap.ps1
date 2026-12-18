param([string] $Source, [string] $FixtureRoot, [switch] $RegressionGate)

$runbook = Join-Path $Source 'docs/features/project-bootstrap.md'
if (-not [IO.File]::Exists($runbook)) { throw 'The documented bootstrap entry point is missing.' }
$recipe = [regex]::Match([IO.File]::ReadAllText($runbook), '(?s)<!-- bootstrap-command -->\s*```powershell\r?\n(.*?)\r?\n```')
Assert-True $recipe.Success 'The runbook must contain the single bootstrap invocation.'
$run = [scriptblock]::Create($recipe.Groups[1].Value)
. (Join-Path $Source 'scripts/EfesUpdate.ps1')

$origin = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'reviewed EFES source')).FullName
Copy-Item -LiteralPath @((Join-Path $Source 'scripts'), (Join-Path $Source 'templates'),
    (Join-Path $Source 'skills'), (Join-Path $Source 'efes-release.json')) -Recurse -Destination $origin
& git -C $origin init -q
& git -C $origin add -- .
& git -C $origin -c user.name='EFES Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -qm 'Fixture without bootstrap runbook'
Assert-True ($LASTEXITCODE -eq 0) 'Could not commit the older bootstrap fixture.'
$olderCommit = (& git -C $origin rev-parse HEAD).Trim()
$fixtureDocs = Join-Path $origin 'docs/features'
$null = [IO.Directory]::CreateDirectory($fixtureDocs)
Copy-Item -LiteralPath $runbook -Destination $fixtureDocs
& git -C $origin add -- docs/features/project-bootstrap.md
& git -C $origin -c user.name='EFES Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -qm 'Approved EFES fixture'
Assert-True ($LASTEXITCODE -eq 0) 'Could not commit the reviewed bootstrap fixture.'
$reviewedCommit = (& git -C $origin rev-parse HEAD).Trim()
$goal = 'Plot Efe''s CSV; $(throw ''goal must be data'')'
$profile = 'commercial_product'
$reviewedCheckout = $null
$enableGraphify = $null
$excludeComponents = @()
$verifyOnly = $false

$sessionId = [Guid]::Empty
$fixtureThread = if ([Guid]::TryParse($env:CODEX_THREAD_ID, [ref]$sessionId) -and $sessionId -ne [Guid]::Empty) {
    $env:CODEX_THREAD_ID
} else { [Guid]::NewGuid().ToString() }
$environment = @{
    CODEX_THREAD_ID = $fixtureThread
    GIT_ALLOW_PROTOCOL = 'file'
    GIT_TERMINAL_PROMPT = '0'
    GIT_CONFIG_COUNT = (([int]$env:GIT_CONFIG_COUNT + 1).ToString())
}
$environment["GIT_CONFIG_KEY_$([int]$env:GIT_CONFIG_COUNT)"] = "url.$origin.insteadOf"
$environment["GIT_CONFIG_VALUE_$([int]$env:GIT_CONFIG_COUNT)"] = 'https://github.com/Lnchol/efes.git'
$toolDirectory = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'bootstrap tool fixture')).FullName
$graphifyCalled = Join-Path $toolDirectory 'called.txt'
[IO.File]::WriteAllLines((Join-Path $toolDirectory 'graphify.cmd'), @('@echo off', 'if not "%*"=="--version" exit /b 2',
    'echo called>"%~dp0called.txt"', 'echo graphify 0.9.125', 'exit /b 0'))
$fixtureGit = (Get-Command git -CommandType Application | Select-Object -First 1).Source
$environment.PATH = "$toolDirectory;$(Split-Path -Parent $fixtureGit);$env:SystemRoot\System32"
$previous = @{}
foreach ($key in $environment.Keys) { $previous[$key] = [Environment]::GetEnvironmentVariable($key) }

function Invoke-ProjectBootstrapFixture([switch] $Report) {
    Push-Location -LiteralPath $project
    try {
        $envelope = & $run
        if ($Report) { $envelope } else { $envelope.Installation }
    } finally { Pop-Location }
}

function Get-FixtureFileSnapshot([string] $Root) {
    $files = @(Get-ChildItem -LiteralPath $Root -File -Recurse -Force | Sort-Object FullName | ForEach-Object {
        '{0} {1}' -f $_.FullName.Substring($Root.Length + 1), (Get-FileHash -LiteralPath $_.FullName).Hash
    })
    [pscustomobject]@{ Count = $files.Count; Hash = Get-EfesLfHash ($files -join "`n") }
}

function Measure-FixtureWrites([string] $Root, [scriptblock] $Operation, [string] $Filter = '*') {
    $id = 'efes-fixture-' + [Guid]::NewGuid().ToString('N')
    $events = @('Created', 'Changed', 'Deleted', 'Renamed', 'Error')
    $watcher = [IO.FileSystemWatcher]::new($Root)
    $watcher.IncludeSubdirectories = $true
    $watcher.Filter = $Filter
    $watcher.NotifyFilter = [IO.NotifyFilters]'FileName, DirectoryName, LastWrite, Size, Attributes, Security'
    try {
        foreach ($name in $events) {
            $null = Register-ObjectEvent -InputObject $watcher -EventName $name -SourceIdentifier "$id.$name"
        }
        $watcher.EnableRaisingEvents = $true
        $result = & $Operation
        $null = Wait-Event -SourceIdentifier "$id.Created" -Timeout 1
        $recorded = @(Get-Event | Where-Object SourceIdentifier -like "$id.*")
        Assert-True (-not ($recorded | Where-Object SourceIdentifier -eq "$id.Error")) 'Windows file event capture failed.'
        [pscustomobject]@{ Result = $result; Events = @($recorded | ForEach-Object {
            '{0} {1}' -f $_.SourceEventArgs.ChangeType, $_.SourceEventArgs.Name
        }) }
    } finally {
        $watcher.Dispose()
        foreach ($name in $events) {
            Unregister-Event -SourceIdentifier "$id.$name" -ErrorAction SilentlyContinue
            Remove-Event -SourceIdentifier "$id.$name" -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-FixtureCreateDenied([string] $Folder, [scriptblock] $Operation) {
    $originalAcl = Get-Acl -LiteralPath $Folder
    $deniedAcl = Get-Acl -LiteralPath $Folder
    $owner = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $deny = [Security.AccessControl.FileSystemAccessRule]::new($owner, 'CreateFiles', 'Deny')
    $deniedAcl.AddAccessRule($deny)
    Set-Acl -LiteralPath $Folder -AclObject $deniedAcl
    try { & $Operation } finally { Set-Acl -LiteralPath $Folder -AclObject $originalAcl }
}

try {
    foreach ($key in $environment.Keys) { [Environment]::SetEnvironmentVariable($key, $environment[$key]) }

    $project = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'clean project with spaces')).FullName
    & git -C $project init -q
    $emptyProject = Get-FixtureFileSnapshot $project
    $cleanRun = Invoke-ProjectBootstrapFixture -Report
    $result = $cleanRun.Installation
    Assert-True ($result.Status -eq 'ok' -and $result.Source.Provenance -eq 'verified' -and $result.Source.Commit -ceq $reviewedCommit) 'The documented command must bootstrap the approved pin without a local EFES argument.'
    $receipt = Get-Content -LiteralPath (Join-Path $project 'docs/efes/manifest.json') -Raw | ConvertFrom-Json
    Assert-True ($receipt.upstream.commit -ceq $reviewedCommit -and $receipt.upstream.ref -ceq $reviewedCommit) 'The existing installer must record the pin in the target receipt.'
    Assert-True ($receipt.profile.wiring -eq 'codex-v1' -and $receipt.profile.founderEnabled -eq $true -and
        $receipt.profile.policyExcludedComponents -contains 'skill:efes-code-map' -and $result.Graphify.Status -eq 'excluded' -and
        -not [IO.File]::Exists($graphifyCalled)) 'The v1 commercial profile must include Founder and leave even an available Graphify CLI off by default.'
    foreach ($layout in @('.agents/skills', '.claude/skills')) {
        foreach ($skill in @('smart-routing', 'wrap-session', 'starter-check', 'founder')) {
            $skillPath = "$layout/$skill/SKILL.md"
            Assert-True ([IO.File]::Exists((Join-Path $project $skillPath)) -and
                $receipt.components."skill:$skill".files.$skillPath -match '^[A-F0-9]{64}$') "Expected installed and tracked component $skillPath."
        }
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $project "$layout/efes-code-map"))) 'The wrapper is optional and must stay absent under the default policy.'
    }
    $generatedRules = [IO.File]::ReadAllText((Join-Path $project 'AGENTS.md'))
    Assert-True ([Text.Encoding]::UTF8.GetByteCount($generatedRules) -lt 1700 -and $generatedRules -match 'Smart Office Intake' -and $generatedRules -match 'policyExcludedComponents' -and
        $generatedRules -notmatch 'Query-CodeMap' -and ([IO.File]::ReadAllText((Join-Path $project 'CLAUDE.md'))).Trim() -ceq '@AGENTS.md') 'Generated rules must be compact, respect selection, and keep one shared startup rule.'
    $config = Get-Content -LiteralPath (Join-Path $project 'docs/memory/project.json') -Raw | ConvertFrom-Json
    $context = [IO.File]::ReadAllText((Join-Path $project 'docs/memory/context.md'))
    Assert-True ($context.Contains($goal) -and $config.intent -ceq $profile -and -not (Test-Path -LiteralPath (Join-Path $project 'scripts/Apply-Efes.ps1'))) 'The entry point must treat the goal and profile as data and stage the installer outside the target.'
    $routerText = [IO.File]::ReadAllText((Join-Path $project '.agents/skills/smart-routing/SKILL.md'))
    Assert-True ($routerText -match '(?m)^## Project skill selection\r?$' -and $context -notmatch '## Optional skills') 'Bootstrap must install the selection guidance and leave shortlist selection to Head Ants.'
    $receiptPath = Join-Path $project 'docs/efes/manifest.json'
    $receiptBefore = (Get-FileHash -LiteralPath $receiptPath).Hash
    $installedProject = Get-FixtureFileSnapshot $project
    Assert-True ($installedProject.Count -gt $emptyProject.Count -and $cleanRun.ExitCode -eq 1 -and
        $cleanRun.Status -eq 'NOT READY') 'A clean fixture install must add files and surface the missing Codex runtime.'
    Write-Output "EVIDENCE clean install $reviewedCommit files $($emptyProject.Count)->$($installedProject.Count) tree $($emptyProject.Hash)->$($installedProject.Hash) readiness=$($cleanRun.ExitCode)"
    $verifyOnly = $true
    $verification = Invoke-ProjectBootstrapFixture -Report
    Assert-True ($null -eq $verification.Installation -and $verification.Status -eq 'NOT READY' -and $verification.ExitCode -eq 1 -and
        (Get-FileHash -LiteralPath $receiptPath).Hash -ceq $receiptBefore) 'The documented verify-only path must report a real missing-probe blocker and preserve the receipt.'
    $verifyOnly = $false
    $repeat = Measure-FixtureWrites $project { Invoke-ProjectBootstrapFixture -Report }
    $again = $repeat.Result.Installation
    $afterRepeat = Get-FixtureFileSnapshot $project
    Assert-True ($again.Status -eq 'ok' -and $again.Added.Count -eq 0 -and $again.Updated.Count -eq 0 -and
        $again.Conflicts.Count -eq 0 -and $installedProject.Hash -ceq $afterRepeat.Hash) 'Repeating the documented command must preserve all file bytes.'
    Write-Output "EVIDENCE repeat tree $($installedProject.Hash)->$($afterRepeat.Hash) readiness=$($repeat.Result.ExitCode) events=$($repeat.Events.Count)"
    foreach ($event in $repeat.Events) { Write-Output "WRITE EVENT $event" }
    if ($repeat.Events.Count) { Write-Output 'GAP repeat bootstrap wrote to the project despite identical before/after bytes' }
    if ($RegressionGate) {
        $readOnlyRepeat = $null
        $readOnlyError = $null
        try { $readOnlyRepeat = Invoke-FixtureCreateDenied $project { Invoke-ProjectBootstrapFixture -Report } }
        catch { $readOnlyError = $_.Exception.Message }
    }
    $check = & (Join-Path $origin 'scripts/Apply-Efes.ps1') -Path $project -ExpectedCommit $reviewedCommit -Offline -Mode Check
    Assert-True (($check.UpdatePlan.ComponentIdentities | Where-Object Id -eq 'instructions:AGENTS.md').Status -eq 'match' -and
        ($check.UpdatePlan.Items | Where-Object Id -eq 'skill:efes-code-map').State -eq 'excluded') 'Pinned Check must use the persisted policy and the rendered rule identity.'
    & (Join-Path $PSScriptRoot 'Test-EfesReadiness.ps1') -Project $project -Source $origin -ExpectedCommit $reviewedCommit

    $dirtyPath = '.agents/skills/smart-routing/SKILL.md'
    [IO.File]::AppendAllText((Join-Path $project $dirtyPath), "`r`nProject customization.`r`n")
    $dirtyBefore = (Get-FileHash -LiteralPath (Join-Path $project $dirtyPath)).Hash
    $enableGraphify = $true
    $optIn = Invoke-ProjectBootstrapFixture
    $dirtyAfter = (Get-FileHash -LiteralPath (Join-Path $project $dirtyPath)).Hash
    Assert-True ($dirtyAfter -ceq $dirtyBefore -and $optIn.Conflicts -contains '.agents/skills/smart-routing' -and
        $optIn.Graphify.Status -eq 'available' -and [IO.File]::Exists($graphifyCalled) -and
        $optIn.Map.Status -eq 'pending' -and -not (Test-Path -LiteralPath (Join-Path $project 'graphify-out'))) 'Explicit Graphify opt-in must probe the existing tool without building a map or replacing a modified managed skill.'
    & (Join-Path $PSScriptRoot 'Test-EfesReadiness.ps1') -Project $project -Source $origin -ExpectedCommit $reviewedCommit -GraphifyUnavailable
    Write-Output "PRESERVE $dirtyPath $dirtyBefore $dirtyAfter"
    [IO.File]::Delete($graphifyCalled)
    $enableGraphify = $false
    $optOut = Invoke-ProjectBootstrapFixture
    $leftoverMap = $optOut.UpdatePlan.Items | Where-Object Id -eq 'skill:efes-code-map'
    Assert-True ($optOut.Graphify.Status -eq 'excluded' -and -not [IO.File]::Exists($graphifyCalled) -and
        $leftoverMap.PresentPaths -contains '.agents/skills/efes-code-map/SKILL.md' -and
        $optOut.Conflicts -contains '.agents/skills/efes-code-map/SKILL.md') 'Opt-out must stop tool invocation and explicitly report existing excluded files without removing them.'
    Write-Output "EXCLUDED GRAPHIFY PATHS $($leftoverMap.PresentPaths -join ', ')"

    $project = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'existing project with spaces')).FullName
    & git -C $project init -q
    $owned = [ordered]@{
        'AGENTS.md' = "# Host rules`r`nKeep our release checklist.`r`n"
        'CLAUDE.md' = "Use the host review notes.`r`n"
        'docs/memory/project.json' = '{"schemaVersion":1,"intent":"external_user_product","founder":{"enabled":true}}'
        'docs/memory/context.md' = "# Existing handoff`r`nProject-specific goal.`r`n`r`n## Optional skills`r`n`r`n- webapp-testing for the customer portal.`r`n"
        '.agents/skills/founder/SKILL.md' = 'Project-owned Founder notes.'
        '.agents/skills/remotion-best-practices/SKILL.md' = 'Project-owned video notes.'
    }
    $before = @{}
    foreach ($rel in $owned.Keys) {
        $path = Join-Path $project $rel
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $path))
        [IO.File]::WriteAllText($path, $owned[$rel])
        $before[$rel] = (Get-FileHash -LiteralPath $path).Hash
    }
    $reviewedCheckout = $origin
    $enableGraphify = $true
    $excludeComponents = @('skill:efes-code-map', 'skill:remotion-best-practices')
    $existing = Invoke-ProjectBootstrapFixture
    $existingReceipt = Get-Content -LiteralPath (Join-Path $project 'docs/efes/manifest.json') -Raw | ConvertFrom-Json
    Assert-True ($existing.Status -eq 'ok' -and $existing.Source.Commit -ceq $reviewedCommit -and
        $existingReceipt.profile.projectIntent -eq 'external_user_product' -and $existingReceipt.profile.founderEnabled -eq $false -and
        $existingReceipt.profile.policyExcludedComponents -contains 'skill:founder' -and
        $existingReceipt.profile.excludedComponents -contains 'skill:remotion-best-practices' -and
        $existing.Graphify.Status -eq 'excluded' -and -not [IO.File]::Exists($graphifyCalled) -and
        -not (Test-Path -LiteralPath (Join-Path $project '.claude/skills/founder'))) 'The existing project intent and explicit exclusions must override the requested profile and Graphify opt-in.'
    foreach ($rel in $owned.Keys) {
        $after = (Get-FileHash -LiteralPath (Join-Path $project $rel)).Hash
        Assert-True ($after -ceq $before[$rel]) "Preserve the exact bytes of $rel."
        Write-Output "PRESERVE $rel $($before[$rel]) $after"
    }
    $expectedConflicts = @('AGENTS.md', 'CLAUDE.md', '.agents/skills/founder/SKILL.md', '.agents/skills/remotion-best-practices/SKILL.md')
    Assert-True (-not (Compare-Object @($expectedConflicts | Sort-Object) @($existing.Conflicts | Sort-Object))) 'Report the exact user rule conflicts and excluded files still on disk.'
    Write-Output "CONFLICTS $($existing.Conflicts -join ', ')"
    $existingReceiptPath = Join-Path $project 'docs/efes/manifest.json'
    $existingReceiptHash = (Get-FileHash -LiteralPath $existingReceiptPath).Hash
    $enableGraphify = $null
    $excludeComponents = @()
    $repeatExisting = Invoke-ProjectBootstrapFixture
    Assert-True ($repeatExisting.Added.Count -eq 0 -and $repeatExisting.Updated.Count -eq 0 -and
        $repeatExisting.Graphify.Status -eq 'excluded' -and $repeatExisting.Conflicts.Count -eq $expectedConflicts.Count -and
        (Get-FileHash -LiteralPath $existingReceiptPath).Hash -ceq $existingReceiptHash) 'A repeated run must leave the customized project and its receipt unchanged while reporting the remaining conflicts.'
    Write-Output 'PASS bootstrap clean and existing projects, literal goal and profile, spaces, and repeat setup'

    function Assert-BootstrapBlocked([string] $Reason) {
        $failure = $null
        try { $null = Invoke-ProjectBootstrapFixture } catch { $failure = $_.Exception.Message }
        Assert-True ($failure -match $Reason) "Bootstrap must stop with actionable guidance for '$Reason'. Received '$failure'."
    }

    $pinnedApply = Join-Path $origin 'scripts/Apply-Efes.ps1'
    $pinnedVerifier = Join-Path $origin 'scripts/Test-EfesReady.ps1'
    if ($RegressionGate) {
    $baselineCommit = git -C $Source rev-parse --verify --quiet 'refs/tags/v1.0.0^{commit}'
    Assert-True ($LASTEXITCODE -eq 0 -and $baselineCommit -ceq '13000bb7a7e01636690656e60fe8a2cfece78f45') 'The regression gate requires the reviewed public v1.0.0 baseline in local Git.'
    $baseline = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'public EFES baseline')).FullName
    $baselineArchive = Join-Path $FixtureRoot 'baseline.zip'
    & git --no-replace-objects -C $Source archive --format=zip -o $baselineArchive $baselineCommit `
        efes-release.json scripts templates/project skills
    Assert-True ($LASTEXITCODE -eq 0) 'The local public EFES baseline must be available.'
    [IO.Compression.ZipFile]::ExtractToDirectory($baselineArchive, $baseline)
    $project = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'upgrade project with spaces')).FullName
    & git -C $project init -q
    & git -C $project config --local core.autocrlf false
    $baselineInstall = & (Join-Path $baseline 'scripts/Apply-Efes.ps1') -Path $project -Goal 'Existing goal' `
        -ProjectIntent commercial_product -ExcludeComponents 'skill:efes-code-map'
    Assert-True ($baselineInstall.Status -eq 'ok' -and $baselineInstall.Source.Version -eq '1.0.0') 'Install public v1.0.0 as the real upgrade baseline.'
    $app = Join-Path $project 'app.txt'
    [IO.File]::WriteAllText($app, 'committed')
    & git -C $project add -- .
    & git -C $project -c user.name='EFES Test' -c user.email='efes@example.invalid' -c commit.gpgsign=false commit -qm 'Existing project with public EFES'
    Assert-True ($LASTEXITCODE -eq 0) 'Could not commit the upgrade fixture baseline.'
    [IO.File]::WriteAllText($app, 'staged')
    & git -C $project add -- app.txt
    [IO.File]::WriteAllText($app, 'unstaged working copy')
    [IO.File]::WriteAllText((Join-Path $project 'untracked.txt'), 'untracked host file')
    [IO.File]::AppendAllText((Join-Path $project 'AGENTS.md'), "`nKeep the host release checklist.`n")
    $headBefore = (& git -C $project rev-parse HEAD).Trim()
    $hostPaths = @('app.txt', 'AGENTS.md', 'untracked.txt', 'docs/memory/context.md')
    $hostStatus = (& git --no-optional-locks -C $project status --porcelain=v1 --untracked-files=all -- $hostPaths) -join ' | '
    Assert-True ($hostStatus -match 'MM app\.txt' -and $hostStatus -match '\?\? untracked\.txt') 'The upgrade fixture must have both staged and unstaged changes.'
    $hostHashes = @{}
    foreach ($rel in $hostPaths + '.git/index') { $hostHashes[$rel] = (Get-FileHash -LiteralPath (Join-Path $project $rel)).Hash }

    $pin = @{ Path = $project; Offline = $true; ExpectedCommit = $reviewedCommit }
    $beforeDryRun = Get-FixtureFileSnapshot $project
    $dryRun = Measure-FixtureWrites $project { & $pinnedApply @pin -DryRun }
    $afterDryRun = Get-FixtureFileSnapshot $project
    $plannedRouter = $dryRun.Result.UpdatePlan.Items | Where-Object Id -eq 'skill:smart-routing'
    Assert-True ($dryRun.Result.Status -eq 'planned' -and $dryRun.Result.Mode -eq 'Plan' -and
        $plannedRouter.State -eq 'outdated' -and $beforeDryRun.Hash -ceq $afterDryRun.Hash -and -not $dryRun.Events.Count) 'A nontrivial pinned dry-run must plan the upgrade without project writes.'
    Write-Output "PASS pinned dry-run $($dryRun.Result.Status) tree $($beforeDryRun.Hash)->$($afterDryRun.Hash) events=$($dryRun.Events.Count)"

    $router = '.agents/skills/smart-routing/SKILL.md'
    $routerBefore = (Get-FileHash -LiteralPath (Join-Path $project $router)).Hash
    $localUpgrade = Invoke-ProjectBootstrapFixture -Report
    $routerAfter = (Get-FileHash -LiteralPath (Join-Path $project $router)).Hash
    $afterUpgrade = Get-FixtureFileSnapshot $project
    $upgradeReceipt = Read-EfesHostManifest $project
    $upgradeConflict = $localUpgrade.Readiness.Capabilities | Where-Object Id -eq 'instructions:AGENTS.md'
    Assert-True ($localUpgrade.Installation.Status -eq 'ok' -and $upgradeReceipt.profile.wiring -eq 'codex-v1' -and
        $upgradeReceipt.upstream.commit -ceq $reviewedCommit -and $routerBefore -cne $routerAfter -and
        $localUpgrade.Installation.Updated -contains '.agents/skills/smart-routing' -and
        $localUpgrade.Installation.Conflicts -contains 'AGENTS.md' -and $upgradeConflict.Status -eq 'CONFLICT' -and
        $localUpgrade.ExitCode -eq 1) 'The offline bootstrap must upgrade the public install, preserve customized rules, and report their readiness conflict.'
    foreach ($rel in $hostPaths + '.git/index') {
        $hash = (Get-FileHash -LiteralPath (Join-Path $project $rel)).Hash
        Assert-True ($hash -ceq $hostHashes[$rel]) "Offline upgrade changed host file $rel."
        Write-Output "PRESERVE upgrade $rel $($hostHashes[$rel]) $hash"
    }
    $afterStatus = (& git --no-optional-locks -C $project status --porcelain=v1 --untracked-files=all -- $hostPaths) -join ' | '
    Assert-True ((& git -C $project rev-parse HEAD).Trim() -ceq $headBefore -and $afterStatus -ceq $hostStatus) 'Offline upgrade must preserve host Git state and history.'
    Write-Output "PASS public baseline $baselineCommit to reviewed offline pin $reviewedCommit, router $routerBefore->$routerAfter, tree $($afterDryRun.Hash)->$($afterUpgrade.Hash), readiness=$($localUpgrade.ExitCode)"
    Write-Output "EVIDENCE host HEAD $headBefore; status $hostStatus -> $afterStatus"

    $receiptPath = Join-Path $project 'docs/efes/manifest.json'
    $goodReceipt = [IO.File]::ReadAllBytes($receiptPath)
    try {
        $upgradeReceipt.schemaVersion = 99
        Write-EfesJsonFile $receiptPath $upgradeReceipt
        $badSchema = Get-FixtureFileSnapshot $project
        Assert-BootstrapBlocked 'compatibility|schema'
        $reported = & $pinnedVerifier -Path $project -ExpectedCommit $reviewedCommit -Format Object
        $verifyExit = $LASTEXITCODE
        $blockedSchema = Get-FixtureFileSnapshot $project
        Assert-True ($verifyExit -eq 1 -and $reported.Status -eq 'NOT READY' -and $badSchema.Hash -ceq $blockedSchema.Hash) 'An incompatible receipt must be preserved and unable to reach READY.'
        Write-Output "PASS incompatible schema: apply threw, verifier=$verifyExit, tree $($badSchema.Hash)->$($blockedSchema.Hash)"
    } finally { [IO.File]::WriteAllBytes($receiptPath, $goodReceipt) }

    $beforeInterruption = Get-FixtureFileSnapshot $project
    $contextFile = 'docs/memory/context.md'
    $partialFolder = 'docs/efes/interrupted-staging/nested'
    $partial = "$partialFolder/half-written.txt"
    $tx = Start-EfesTransaction $project
    Backup-EfesTxFile $tx $project @($contextFile, $partial)
    $null = [IO.Directory]::CreateDirectory((Join-Path $project $partialFolder))
    [IO.File]::WriteAllText((Join-Path $project $contextFile), 'interrupted write')
    [IO.File]::WriteAllText((Join-Path $project $partial), 'uncommitted addition')
    $interrupted = Get-FixtureFileSnapshot $project
    $planBlocked = $false
    try { $null = & $pinnedApply @pin -DryRun } catch { $planBlocked = $_.Exception.Message -match 'interrupted.*-Mode Apply' }
    $verifyOnly = $true
    $interruptedRun = Invoke-ProjectBootstrapFixture -Report
    $verifyOnly = $false
    $readonlySnapshot = Get-FixtureFileSnapshot $project
    $releaseBlock = $interruptedRun.Readiness.Capabilities | Where-Object Id -eq 'release:efes'
    Assert-True ($planBlocked -and $interruptedRun.ExitCode -eq 1 -and $releaseBlock.Status -eq 'BLOCKED' -and
        $releaseBlock.Probe -eq 'Pinned Check did not complete' -and $interrupted.Hash -ceq $readonlySnapshot.Hash -and
        [IO.File]::Exists($tx.JournalPath)) 'Dry-run and verify-only must block on the interrupted journal without changing its bytes or reaching READY.'
    Write-Output "PASS interrupted dry-run threw, verify-only=$($interruptedRun.ExitCode), tree $($interrupted.Hash)->$($readonlySnapshot.Hash)"
    Invoke-FixtureCreateDenied $project { Assert-BootstrapBlocked 'write access' }
    Assert-True ((Get-FixtureFileSnapshot $project).Hash -ceq $interrupted.Hash) 'Denied recovery must preserve its interrupted file snapshot.'
    $recoveryRun = Invoke-ProjectBootstrapFixture -Report
    $recoveredSnapshot = Get-FixtureFileSnapshot $project
    Assert-True ($recoveryRun.Installation.Transaction.Recovered -and -not [IO.Directory]::Exists($tx.Dir) -and
        $recoveredSnapshot.Hash -ceq $beforeInterruption.Hash -and $recoveryRun.ExitCode -eq 1) 'Apply must restore the pre-interruption tree, remove its journal, and preserve the existing readiness blocker.'
    $interruptedResidue = [IO.Directory]::Exists((Join-Path $project 'docs/efes/interrupted-staging'))
    Write-Output "PASS interrupted recovery: recovered=$($recoveryRun.Installation.Transaction.Recovered), journal removed, tree $($beforeInterruption.Hash)->$($recoveredSnapshot.Hash), readiness=$($recoveryRun.ExitCode)"

    $project = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'late apply failure')).FullName
    & git -C $project init -q
    [IO.File]::WriteAllText((Join-Path $project 'owned.txt'), 'preserve on failed apply')
    $receiptFolder = Join-Path $project 'docs/efes'
    $null = [IO.Directory]::CreateDirectory($receiptFolder)
    $ownedEmpty = [IO.Directory]::CreateDirectory((Join-Path $project '.agents/skills/owner-empty')).FullName
    foreach ($license in 'ponytail-LICENSE.txt', 'superpowers-LICENSE.txt') {
        [IO.File]::WriteAllText((Join-Path $receiptFolder $license), 'pre-existing fixture file')
    }
    $beforeFailure = Get-FixtureFileSnapshot $project
    $dirsBefore = @(Get-ChildItem -LiteralPath $project -Directory -Recurse -Force | ForEach-Object FullName)
    $rollback = Measure-FixtureWrites $project -Filter 'AGENTS.md' -Operation {
        # Preserve existing licenses so the deny reaches the temporary receipt write after project wiring.
        Invoke-FixtureCreateDenied $receiptFolder { Assert-BootstrapBlocked '[\\/]docs[\\/]efes[\\/]\.efes-json-' }
    }
    $failedSnapshot = Get-FixtureFileSnapshot $project
    $failedReport = & $pinnedVerifier -Path $project -ExpectedCommit $reviewedCommit -Format Object
    $failureExit = $LASTEXITCODE
    Assert-True ($beforeFailure.Hash -ceq $failedSnapshot.Hash -and $rollback.Events -contains 'Created AGENTS.md' -and
        $rollback.Events -contains 'Deleted AGENTS.md' -and
        -not (Get-ChildItem -LiteralPath $project -Directory -Force -Filter '.efes-update-*') -and
        [IO.Directory]::Exists($ownedEmpty) -and
        $failureExit -eq 1 -and $failedReport.Status -eq 'NOT READY') 'A failure at the final manifest write must roll back file changes and block readiness.'
    $leftoverDirs = @(Get-ChildItem -LiteralPath $project -Directory -Recurse -Force | Where-Object FullName -notin $dirsBefore)
    Write-Output "PASS late apply failure: AGENTS.md created then rolled back, journal removed, tree $($beforeFailure.Hash)->$($failedSnapshot.Hash), verifier=$failureExit"
    Write-Output "EVIDENCE rollback residual directories=$($leftoverDirs.Count)"
    $retry = Invoke-ProjectBootstrapFixture -Report
    Assert-True ($retry.Installation.Status -eq 'ok' -and -not $retry.Installation.Conflicts.Count -and $retry.ExitCode -eq 1 -and
        [IO.File]::Exists((Join-Path $receiptFolder 'manifest.json'))) 'After access is restored, the same bootstrap must retry without conflicts.'
    Write-Output "PASS retry after rollback: $($retry.Installation.Status), conflicts=$($retry.Installation.Conflicts.Count), readiness=$($retry.ExitCode)"
    }

    $project = (New-Item -ItemType Directory -Path (Join-Path $FixtureRoot 'blocked bootstrap')).FullName
    & git -C $project init -q
    $env:CODEX_THREAD_ID = $null
    Assert-BootstrapBlocked 'Open .*Codex'
    $env:CODEX_THREAD_ID = $environment.CODEX_THREAD_ID
    $savedPath = $env:PATH
    $env:PATH = ''
    try { Assert-BootstrapBlocked 'Git for Windows' } finally { $env:PATH = $savedPath }
    $profile = 'unsupported'
    Assert-BootstrapBlocked 'ProjectIntent|ValidateSet|profile'
    $profile = 'unknown'
    $subfolder = (New-Item -ItemType Directory -Path (Join-Path $project 'nested')).FullName
    $rootProject = $project
    $project = $subfolder
    Assert-BootstrapBlocked 'Open .*Git repository root'
    $project = $rootProject
    $savedCommit = $reviewedCommit
    $reviewedCommit = '0' * 40
    Assert-BootstrapBlocked 'approved commit|reviewed checkout'
    $reviewedCommit = $olderCommit
    Assert-BootstrapBlocked 'approved EFES commit containing the v1 bootstrap'
    $reviewedCommit = $savedCommit

    $beforePermission = Get-FixtureFileSnapshot $project
    Invoke-FixtureCreateDenied $project { Assert-BootstrapBlocked 'write access' }
    $afterPermission = Get-FixtureFileSnapshot $project
    $deniedReport = & $pinnedVerifier -Path $project -ExpectedCommit $reviewedCommit -Format Object
    $deniedExit = $LASTEXITCODE
    Assert-True ($beforePermission.Hash -ceq $afterPermission.Hash -and $deniedExit -eq 1 -and
        $deniedReport.Status -eq 'NOT READY') 'Denied bootstrap must preserve file bytes and leave a non-ready project.'
    Write-Output "PASS denied project write: apply threw, verifier=$deniedExit, tree $($beforePermission.Hash)->$($afterPermission.Hash)"
    $unexpected = @(Get-ChildItem -LiteralPath $project -Force | Where-Object Name -notin @('.git', 'nested'))
    Assert-True ($unexpected.Count -eq 0 -and -not (Get-ChildItem -LiteralPath $subfolder -Force)) 'Blocked bootstrap preflight must leave project files untouched.'
    Write-Output 'PASS bootstrap preflight blocks unsupported client, missing Git, invalid profile or root, unavailable or old pins, and denied writes'
    if ($RegressionGate) {
        $failures = @(
            if ($repeat.Events.Count) { 'unchanged bootstrap performed project filesystem writes' }
            if ($readOnlyRepeat.Installation.Status -ne 'ok') { "unchanged bootstrap required write permission: $readOnlyError" }
            if ($interruptedResidue) { 'interrupted recovery left a newly created directory' }
            if ($leftoverDirs.Count) { "late rollback left $($leftoverDirs.Count) new empty directories" }
        )
        Assert-True (-not $failures.Count) "Task 06 gate failed: $($failures -join ' | ')"
    }
} finally {
    foreach ($key in $previous.Keys) {
        if ($null -eq $previous[$key]) { [Environment]::SetEnvironmentVariable($key, [NullString]::Value) }
        else { [Environment]::SetEnvironmentVariable($key, $previous[$key]) }
    }
}
