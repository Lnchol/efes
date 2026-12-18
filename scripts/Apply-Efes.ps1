[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Path,
    [string] $Goal,
    [ValidateSet('AGENTS.md', 'CLAUDE.md')][string[]] $AdoptRules = @(),
    [switch] $InstallGraphify,
    [ValidateSet('commercial_product', 'external_user_product', 'personal_internal', 'unknown')][string] $ProjectIntent = 'unknown',
    [switch] $DisableFounder,
    [ValidateSet('Apply', 'Check', 'Plan')][string] $Mode = 'Apply',
    [switch] $DryRun,
    [switch] $CheckUpstream,
    [ValidateSet('stable', 'main')][string] $Channel,
    [string] $Ref,
    [string] $UpstreamUrl,
    [ValidatePattern('\A[0-9a-f]{40}\z')][string] $ExpectedCommit,
    [switch] $Offline,
    [switch] $Bootstrap,
    [switch] $EnableGraphify,
    [string[]] $ExcludeComponents = @(),
    [switch] $AllowBreaking
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
if ($Bootstrap -and (-not $ExpectedCommit -or -not $Offline -or $DryRun -or $Mode -ne 'Apply')) {
    throw 'Run the bootstrap with an approved local commit in Apply mode.'
}
if (($ExpectedCommit -or $Offline) -and $InstallGraphify) {
    throw 'Apply an approved EFES release separately from optional Graphify package installation.'
}
$source = Split-Path -Parent $PSScriptRoot
. (Join-Path $source 'skills/efes-code-map/GraphifyCli.ps1')
. (Join-Path $source 'scripts/EfesUpdate.ps1')
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$project = Get-Item -LiteralPath $Path -Force
if (-not $project.PSIsContainer -or ($project.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Choose a real project folder.'
}
$root = $project.FullName
$lockKey = if ($env:OS -eq 'Windows_NT') { $root.ToUpperInvariant() } else { $root }
$mutex = [Threading.Mutex]::new($false, ('EfesBootstrap-' + (Get-EfesLfHash $lockKey)))
$ownsLock = $false
$pinnedScratch = $null
try {
try { $ownsLock = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $ownsLock = $true }
if (-not $ownsLock) { throw "Efes setup is already running for '$root'." }

$added = [System.Collections.Generic.List[string]]::new()
$preserved = [System.Collections.Generic.List[string]]::new()
$updated = [System.Collections.Generic.List[string]]::new()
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
    $deleted = @(& {
        $ErrorActionPreference = 'SilentlyContinue'
        $unstaged = & $git.Source -C $root ls-files --deleted 2>$null
        if ($LASTEXITCODE -ne 0) { throw 'Git index state could not be read. Fix the index before applying Efes.' }
        $staged = & $git.Source -C $root diff --cached --no-renames --name-only --diff-filter=D --relative -- . 2>$null
        if ($LASTEXITCODE -ne 0) { throw 'Git staged state could not be read. Fix the index before applying Efes.' }
        $unstaged
        $staged
    })
} else {
    for ($folder = $project; $folder; $folder = $folder.Parent) {
        $marker = Join-Path $folder.FullName '.git'
        if ([IO.File]::Exists($marker) -or [IO.Directory]::Exists($marker)) {
            throw 'Git worktree state could not be read. Make Git and the project metadata available before applying Efes.'
        }
    }
}

$effectiveMode = if ($DryRun) { 'Plan' } else { $Mode }
$recovery = [pscustomobject]@{ Recovered = $false }
$sourceOptions = @{}
if ($ExpectedCommit) {
    $scratchPath = Join-Path ([IO.Path]::GetTempPath()) ('efes-pinned-' + [Guid]::NewGuid().ToString('N'))
    $pinnedScratch = (New-Item -Path $scratchPath -ItemType Directory).FullName
    $sourceOptions.CacheRoot = $pinnedScratch
} elseif (-not $Offline) {
    $recovery = Repair-EfesInterruptedUpdate $root -InspectOnly:($effectiveMode -ne 'Apply')
}

$upstream = Resolve-EfesUpstream -LocalSource $source -Channel $Channel -Ref $Ref -UpstreamUrl $UpstreamUrl `
    -CheckUpstream:$CheckUpstream -ExpectedCommit $ExpectedCommit -Offline:$Offline @sourceOptions
if (-not $upstream.Ok) {
    return [pscustomobject]@{
        Status = 'error'
        Error = $upstream.Error
        Mode = $effectiveMode
        Source = $upstream | Add-Member -NotePropertyName Provenance -NotePropertyValue 'unverified' -PassThru
        UpdatePlan = $null
        Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $false }
        Added = @()
        Updated = @()
        Preserved = @()
        Conflicts = @()
        Graphify = $null
        Map = $null
    }
}
$contentSource = $upstream.SourceRoot
if ($upstream.PinVerified) {
    $recovery = Repair-EfesInterruptedUpdate $root -InspectOnly:($effectiveMode -ne 'Apply') -CheckWriteAccess:$Bootstrap
}

$knownLegacyAgentsHashes = @(
    '3FF595824A338C5599D23BCD65B63CF468A2FB29B12B4FB181A742FAF6C67FE3',
    'E403FCDE944D4A6F047364F0003779D91378CBBB397FD536A0592BEFD92BC15D',
    '57127D4401B559A42433D1C045E07E9483B768484709B26933130315BF171FDC',
    '818ABD60F51A796A361A0580FD9071E9FCBA3287B202121E096679206722D384',
    'A7D67FA2F31BE5BA9DAD97E141482F2C6B95B8C230DA9C90D65DA0F2FDDF8E7F',
    '770B6FED4249A154BA80B095AA2CFEBB1DFA400010C6128A649E0B8DE8AFD873',
    'CF7DA553834AA9FC2CC03E4DF3BC465EDA9AE9CC455F8B0453D3CF964D6A482A',
    '1716B772F3F9B90A8F9381B231C68A990A315A550110F2CAF908B36666E90F83',
    'D9D15EA377E83E1775194EF937F9D6B9E46529619340862A96D1EF1DED2E412A',
    '37CBDB73420534AB966EC13A381CF29A8BE63F4A4603F5D2339F1590AE2E7262',
    'BDDABA9BB48959CD5BE754896E35DF12621F114F7DA636C33E92AD1D869DC704',
    'F311E603B941F882B447BB66B523E75C69C90E289280D74001D7E1896140E59B',
    '8E034055343D04CE8B31B71C7370A693B95534D7CF6C79E8357B4A4572144D99',
    'ECD181909855F2E7E1FF775BCD14CA03CF1B6E5F7FAA5E7B15F419198BFA5D37',
    'FDB2F0E6744C1DF9600EEA5DFB18807AFB46A942720386184560FE73A2409C27',
    'C17270E6A9ECF5EE142EF8B504261F6E3770A18E0BE068D0F47502C2DF30AD33'
)
$knownLegacySkillHashes = @{
    'efes-code-map' = @(
        '10794073FCAA9D100AA63198A3D70718C22F69F52C05595C361831B28CE8D828',
        '13B036BA710FF893A1E485FE22465F788C9165C36639CA0ED7FE0971D7E79066',
        '939ACA9F82832409502CCFFAA3AFE2B0F64941368F93D2365C88734CF67A549B',
        'EF918BD29B58BC6379CB96A129577E145A53F4CF6005C9F6B5ED36CF737A977E',
        '4FC5273DB2AA0B443238586C3224934BCED2F956CB22A9CE51E63B1F636A6087',
        'ABC838DE303C5C3984899F3ACCF9BDB30834BBCD21A22D3F36BD0C9F757EF3FC'
    )
    'smart-routing' = @(
        '9E770582A35CF2D7604840706E1107FAFB597CDADBB47192DA2AC27DF0602C07',
        'B99BEBF764BDF8A102ECA7E1ACB0ABC1DF6D94102E5438A53C76BF952A1FB8B0',
        '32C4127EB099A5825E5AA5D6C44300B7AA758E1620E94106FF0CF8FD2983FC79',
        '31BD2B3B5FFFB1A2289B734CD7A259938C2BAF5179744D2BD62CA5DFEB4A1112',
        '03A9C54A9B0A122B06CD0176246C1B157787EBFD7093CF5BE745E7592BA5C403',
        '9FFB31BF64B443D1E7B7287763CA2E6DCAF7C1DD66385FDB0AAE596463A8B8AE',
        'FA9D097EEEE2B37D874419CBA4AF787F3BD528E4834C7D0C9F217B8E5EFAE702',
        '60004B1C778B9C709EF50744542C452E91CE5D59148E63C90FA68CB29912E64D',
        'F0F7AB0A28041C8DBA16036385C054BE13725C0D2A28D363897CC332992D6151',
        '220B59B340B1758553C2BC03EAA55B4DF50170E5401A20B7BDBFED1614F82613',
        '887B6C9C6BA3C5C77395A7537E111ACF4F79C22D4FD9BE409E599EAADA3C25A1',
        'ED95C3CF8810E694DADAF6C747BEC7B3253303E25AEB055FC28C505825FA1567'
    )
    'founder' = @('CDFF02879A9FFA1E932E189DE78095BC0D1F7321F826D6DB6489819C6BA14AFA')
    'design-chief' = @('8FD0BD8518173CA1955ED83D59165D0321FD7FA9801424EE1D7F0FBC32D3FEF6', '2E3D8E1EA05C2494F0E75D0C501CC686F47627B609741DE221CF7178FD7DC316')
    'wrap-session' = @(
        '07AF31B37CE4BC3F0A205DF45A2BEAD8E1200B20F1CBB1D930E2AEE2DC9A5C5E',
        'B0E203ED71939B6FB7199A9A8A7F0FF86223F1D0BEED08B1A3FC12EB5895055B',
        '84ABAC4F57F5C92B0ED0F358F7ACD737D0F47C9E6472DE569359A49DC875694C'
    )
}
$knownLegacyCompanionHashes = @{
    'efes-code-map' = @{
        'GraphifyCli.ps1' = @(
            '6A032448C22D0EAF679705B6379DB9FE060C95F71AF2DBDD397F42B409A49E89',
            '4F8638F72780C99D69B61AA4C11832F49FBCD0DDF42EE7A0F528EC58740CD668',
            'B4806E38FE8890437D46E7664848D4CF395FFE013580948352D7B8CB0226256D',
            'FFEFDEF7C041DA986723E275762C54AE6E22C52B433F730AF32DB418EC6EB9B5'
        )
        'Query-CodeMap.ps1' = @(
            'F30C1640AEFCA9BC93EEEE97A5411800D54DE53F234A9019A495DF2216222CD9',
            '3FE46310BEB3770EE62693B873BBE909DCB344B7BB8EB9B609860EC70EC494C2',
            '711041C7C2B4D4E927526A51874BC81742E98F23A65533D6A3EFB09C69606736'
        )
        'Update-CodeMap.ps1' = @(
            '250CB951CF27D0980F3A69977B2BA918EE40A1B01C8E89869F2DDE9ED9DFBCD8',
            '1838BBF77DD4C4A7C035507BBBF1C44F9C250DBDEBDD7326D5B8BB98FC08F6CB',
            '59B622048A5B9E123FE1AD8A09DB5173476BB041AB9125B87B78F177CEFC4B3F'
        )
    }
}

$skillRoot = Join-Path $contentSource 'skills'
$coreSkillNames = @(
    'grilling', 'ponytail', 'efes-code-map', 'efficient-codebase-navigation',
    'smart-routing', 'design-chief', 'founder', 'frontend-design',
    'remotion-best-practices', 'webapp-testing', 'starter-check', 'wrap-session'
)
$superpowersRoot = Join-Path $skillRoot 'superpowers'
$skills = @(
    foreach ($name in $coreSkillNames) {
        $skill = Get-Item -LiteralPath (Join-Path $skillRoot $name) -ErrorAction SilentlyContinue
        if ($skill -and $skill.PSIsContainer) { $skill }
    }
    if (Test-Path -LiteralPath $superpowersRoot -PathType Container) {
        Get-ChildItem -LiteralPath $superpowersRoot -Directory
    }
)

$agentsTemplate = [IO.File]::ReadAllText((Join-Path $contentSource 'templates/project/AGENTS.md'))
$queryRule = $agentsTemplate -split '\r?\n' | Where-Object { $_ -like 'At the start of every coding task,*efes-code-map*' } | Select-Object -First 1
$agentsWithoutQuery = if ($queryRule) { $agentsTemplate.Replace($queryRule, '').TrimEnd() + "`n" } else { $agentsTemplate }
$existingManifest = Read-EfesHostManifest $root
$codexProfile = $Bootstrap -or $existingManifest.profile.wiring -eq 'codex-v1'
$requestedExclusions = @((@($existingManifest.profile.excludedComponents) + @($ExcludeComponents)) |
    Where-Object { $_ } | Sort-Object -Unique)
$policyExclusions = @()
$installedAgents = $agentsTemplate
$profilePath = 'docs/memory/project.json'
$profileConflict = $false
$projectSettings = $null
if ($codexProfile) {
    if ($InstallGraphify) { throw 'The v1 bootstrap uses an existing Graphify CLI. Run with -EnableGraphify to select it.' }
    $receiptPath = 'docs/efes/manifest.json'
    if ($deleted -contains 'docs' -or $deleted -contains 'docs/efes' -or $deleted -contains $receiptPath) {
        throw "The v1 profile requires '$receiptPath'. Review the tracked deletion before applying Efes."
    }
    $null = Get-EfesProjectFilePath $root $receiptPath
    $effectiveIntent = $ProjectIntent
    try {
        $profileFile = Get-EfesProjectFilePath $root $profilePath
        if ($deleted -contains 'docs' -or $deleted -contains 'docs/memory' -or $deleted -contains $profilePath) {
            throw 'The project profile path was removed.'
        }
        if ([IO.File]::Exists($profileFile)) {
            $projectSettings = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($profileFile))
            if ($projectSettings.intent -notin @('commercial_product', 'external_user_product', 'personal_internal', 'unknown')) {
                throw 'The project profile has no supported intent.'
            }
            $effectiveIntent = [string]$projectSettings.intent
        }
    } catch {
        $effectiveIntent = 'unknown'
        $profileConflict = $true
        $conflicts.Add($profilePath)
        Write-Verbose $_.Exception.Message
    }

    $graphifyEnabled = if ($PSBoundParameters.ContainsKey('EnableGraphify')) { [bool]$EnableGraphify }
                       else { $existingManifest.profile.graphifyEnabled -eq $true }
    $founderEligible = $effectiveIntent -eq 'commercial_product' -and $projectSettings.founder.enabled -ne $false
    if ($DisableFounder -and $requestedExclusions -notcontains 'skill:founder') {
        $requestedExclusions = @($requestedExclusions + 'skill:founder' | Sort-Object)
    }
    $effectiveFounder = $founderEligible -and $requestedExclusions -notcontains 'skill:founder'
    $policyExclusions = @(if (-not $graphifyEnabled) { 'skill:efes-code-map' }; if (-not $founderEligible) { 'skill:founder' })

    $selectionRule = 'Before selecting an EFES skill, read only the profile in `docs/efes/manifest.json`. Skip IDs in `excludedComponents` or `policyExcludedComponents`.'
    $installedAgents = ($agentsWithoutQuery -replace '\r\n', "`n") -replace '\n{3,}', "`n`n"
    $installedAgents = $installedAgents -replace '\A([^\n]+)', "`$1`n`n$selectionRule"
    if (-not $effectiveFounder) { $installedAgents = $installedAgents.Replace(', eligible product/Founder reviews', '') }
} elseif ($PSBoundParameters.ContainsKey('EnableGraphify')) {
    throw 'Select -EnableGraphify through the approved v1 bootstrap or an existing v1 installation.'
}
$effectiveExclusions = @($requestedExclusions + $policyExclusions | Sort-Object -Unique)
$catalog = Get-EfesUpstreamCatalog -SourceRoot $contentSource -Skills $skills -AgentsTemplate $installedAgents
$plan = Get-EfesUpdatePlan -ProjectRoot $root -Upstream $upstream -Catalog $catalog `
    -ExcludeComponents $effectiveExclusions -AllowBreaking:$AllowBreaking `
    -KnownLegacyHashes $knownLegacySkillHashes -KnownLegacyCompanionHashes $knownLegacyCompanionHashes `
    -KnownLegacyAgentsHashes $knownLegacyAgentsHashes -HostManifest $existingManifest
$sourceResult = [pscustomobject]@{
    Repository = $upstream.Repository
    Channel = $upstream.Channel
    ResolvedRef = $upstream.ResolvedRef
    Version = $plan.TargetVersion
    Commit = $upstream.Commit
    FromCache = $upstream.FromCache
    Provenance = if ($upstream.PinVerified) { 'verified' } else { 'unverified' }
}

$planById = @{}
foreach ($item in $plan.Items) { $planById[$item.Id] = $item }
$excludedSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($e in $plan.ExcludedComponents) { $null = $excludedSet.Add($e) }
if ($codexProfile) {
    foreach ($item in $plan.Items) {
        if ($item.State -eq 'excluded') { foreach ($path in $item.PresentPaths) { $conflicts.Add($path) } }
    }
}

if ($effectiveMode -in @('Check', 'Plan')) {
    return [pscustomobject]@{
        Status = if ($plan.Compatible) { 'planned' } else { 'incompatible' }
        Error = $plan.BlockedReason
        Mode = $effectiveMode
        Source = $sourceResult
        UpdatePlan = $plan
        Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $false }
        Added = @()
        Updated = @()
        Preserved = @($plan.Items | Where-Object { $_.State -in @('current', 'locally_modified', 'unknown', 'obsolete', 'excluded') } | ForEach-Object Id)
        Conflicts = $conflicts.ToArray() + @($plan.Items | Where-Object { $_.State -in @('locally_modified', 'unknown', 'obsolete', 'incompatible') } | ForEach-Object Id)
        Graphify = $null
        Map = $null
    }
}

if (-not $plan.Compatible) {
    return [pscustomobject]@{
        Status = 'incompatible'
        Error = $plan.BlockedReason
        Mode = $effectiveMode
        Source = $sourceResult
        UpdatePlan = $plan
        Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $false }
        Added = @()
        Updated = @()
        Preserved = @()
        Conflicts = @($plan.Items | Where-Object State -eq 'incompatible' | ForEach-Object Id)
        Graphify = $null
        Map = $null
    }
}

$tx = $null
$writtenPaths = [System.Collections.Generic.List[string]]::new()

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

function Resolve-ProjectPath([string] $Relative) {
    $parent = $root
    $parts = $Relative.Split('/')
    for ($index = 0; $index -lt ($parts.Length - 1); $index++) {
        $parent = Join-Path $parent $parts[$index]
        $item = Get-Item -LiteralPath $parent -Force -ErrorAction SilentlyContinue
        Assert-RegularItem $item $true
        if (-not $item -and $deleted -contains ($parts[0..$index] -join '/')) { throw "Tracked parent was removed: $parent" }
    }
    Join-Path $parent $parts[-1]
}

function Add-ProjectFile([string] $Relative, [string] $Text) {
    if ($deleted -contains $Relative) { $conflicts.Add($Relative); return }
    try {
        $destination = Resolve-ProjectPath $Relative
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $false
        if ($item) { $preserved.Add($Relative); return }
    } catch { Write-Verbose $_.Exception.Message; $conflicts.Add($Relative); return }
    Backup-EfesTxFile $tx $root $Relative
    $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
    $stream = [IO.File]::Open($destination, [IO.FileMode]::CreateNew)
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
        $stream.Write($bytes, 0, $bytes.Length)
    } finally { $stream.Dispose() }
    $added.Add($Relative)
    $writtenPaths.Add($Relative)
}

function Update-ProjectText([string] $Destination, [string] $Before, [string] $After, [string] $Relative = $null) {
    if ($Relative) { Backup-EfesTxFile $tx $root $Relative }
    $temp = Join-Path (Split-Path -Parent $Destination) ('.efes-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllText($temp, $After, $utf8)
        Assert-RegularItem (Get-Item -LiteralPath $Destination -Force) $false
        if ($utf8.GetString([IO.File]::ReadAllBytes($Destination)) -cne $Before) {
            throw 'The file changed during setup.'
        }
        [IO.File]::Replace($temp, $Destination, [NullString]::Value)
        if ($Relative) { $writtenPaths.Add($Relative) }
    } finally {
        if (Test-Path -LiteralPath $temp -PathType Leaf) { [IO.File]::Delete($temp) }
    }
}

function Set-ProjectInstructions([string] $Name) {
    $compId = "instructions:$Name"
    if ($excludedSet.Contains($compId)) { return }
    $item = Get-ProjectItem $Name
    if ($Name -eq 'AGENTS.md') {
        $template = $installedAgents
        $rule = $queryRule
        if (-not $codexProfile -and -not $queryReady -and -not $item) { Add-ProjectFile $Name $agentsWithoutQuery; return }
    } else {
        $template = [IO.File]::ReadAllText((Join-Path $contentSource "templates/project/$Name"))
        $shared = Get-ProjectItem 'AGENTS.md'
        if (-not $shared -or $shared.PSIsContainer -or ($shared.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            $conflicts.Add($Name)
            return
        }
    }
    if (-not $item) { Add-ProjectFile $Name $template; return }
    if ($deleted -contains $Name) { $conflicts.Add($Name); return }
    $writing = $false
    try {
        Assert-RegularItem $item $false
        $before = $utf8.GetString([IO.File]::ReadAllBytes($item.FullName))
        $trimmed = $before.Trim().TrimStart([char] 0xFEFF)
        $planItem = $planById[$compId]
        if ($Name -eq 'AGENTS.md') {
            $digest = Get-EfesLfHash $trimmed
            $currentHash = Get-EfesLfHash $before
            $safeUpdate = $planItem -and $planItem.State -eq 'outdated'
            if ($codexProfile) {
                if ($currentHash -ceq $catalog[$compId].Files[$Name]) { $preserved.Add($Name); return }
                $baseHash = $existingManifest.components.'instructions:AGENTS.md'.files.'AGENTS.md'
                $safeUpdate = ($safeUpdate -and $currentHash -ceq $baseHash) -or
                    ($digest -cin @((Get-EfesLfHash $agentsTemplate.Trim()), (Get-EfesLfHash $agentsWithoutQuery.Trim())))
            }
            if (($knownLegacyAgentsHashes -contains $digest) -or $safeUpdate) {
                $next = if ($codexProfile -or $queryReady) { $template } else { $agentsWithoutQuery }
                if ($currentHash -ceq (Get-EfesLfHash $next)) { $preserved.Add($Name); return }
                $writing = $true
                Update-ProjectText $item.FullName $before $next $Name
                $updated.Add($Name)
                return
            }
            if ($codexProfile) { $conflicts.Add($Name); return }
            if (-not $queryReady -or -not $rule -or ($before -split '\r?\n') -ccontains $rule) { $preserved.Add($Name); return }
            $known = $trimmed -ceq $agentsWithoutQuery.Trim()
            if (-not $known -and ($AdoptRules -notcontains $Name -or $before -match '(?i)\bGraphify\b|efes-code-map')) {
                $conflicts.Add($Name)
                return
            }
        } else {
            $rule = '@AGENTS.md'
            if ($trimmed -cmatch '(?m)^@(?:\./)?AGENTS\.md[ \t]*\r?$') { $preserved.Add($Name); return }
            if ($planItem -and $planItem.State -eq 'outdated') {
                $writing = $true
                Update-ProjectText $item.FullName $before $template $Name
                $updated.Add($Name)
                return
            }
            $known = $trimmed -cmatch '\A# Project instructions\s+Read and follow \[AGENTS\.md\]\(\./AGENTS\.md\)\.\z'
            if (-not $known -and ($AdoptRules -notcontains $Name -or $before -match '(?i)\bAGENTS\.md\b|\bGraphify\b')) {
                $conflicts.Add($Name)
                return
            }
        }

        if ($known) {
            $after = if ($Name -eq 'AGENTS.md') { $template } else { $before.Replace('Read and follow [AGENTS.md](./AGENTS.md).', $rule) }
        } else {
            $newline = if ($before.Contains([string] [char] 10) -and -not $before.Contains([string] [char] 13)) { [string] [char] 10 } else { [Environment]::NewLine }
            $after = $before + $newline + $newline + $rule + $newline
        }
        $writing = $true
        Update-ProjectText $item.FullName $before $after $Name
        $updated.Add($Name)
    } catch {
        if ($writing) { throw }
        Write-Verbose $_.Exception.Message
        $conflicts.Add($Name)
    }
}

function Test-SameSkillFile([string] $InstalledPath, $Original, [string] $UpstreamHash) {
    $exact = $Original.Extension -ne '.md'
    if ($exact) { $UpstreamHash = Get-EfesFileLfHash $Original.FullName -Exact }
    (Get-EfesFileLfHash $InstalledPath -Exact:$exact) -ceq $UpstreamHash
}

function Update-EfesSkill($Skill, $Folder, [string] $Relative, $Files, [ref] $Writing) {
    $compId = "skill:$($Skill.Name)"
    $planItem = $planById[$compId]
    $manifestOutdated = ($planItem -and $planItem.State -eq 'outdated')

    $entryPath = Join-Path $Folder.FullName 'SKILL.md'
    $entry = Get-Item -LiteralPath $entryPath -Force -ErrorAction SilentlyContinue
    Assert-RegularItem $entry $false
    if ($entry -and -not $manifestOutdated) {
        if (-not $knownLegacySkillHashes.ContainsKey($Skill.Name)) { return $false }
        $digest = Get-EfesFileLfHash $entryPath
        if ($knownLegacySkillHashes[$Skill.Name] -notcontains $digest) { return $false }
    }
    $installed = @(Get-ChildItem -LiteralPath $Folder.FullName -File -Recurse -Force)
    if (-not $entry -and $installed.Count -gt 0) { return $false }

    $fileUpdates = @()
    foreach ($item in $installed) {
        Assert-RegularItem $item $false
        $suffix = $item.FullName.Substring($Folder.FullName.Length + 1).Replace('\', '/')
        $expected = $Files | Where-Object { $_.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/') -ceq $suffix } | Select-Object -First 1
        if (-not $expected) { return $false }
        if (Test-SameSkillFile $item.FullName $expected $catalog[$compId].Files["$Relative/$suffix"]) { continue }
        $itemBefore = $utf8.GetString([IO.File]::ReadAllBytes($item.FullName))
        if (-not $manifestOutdated -and $suffix -cne 'SKILL.md') {
            $knownCompanions = if ($knownLegacyCompanionHashes.ContainsKey($Skill.Name)) { $knownLegacyCompanionHashes[$Skill.Name][$item.Name] } else { $null }
            if (-not $knownCompanions -or ($knownCompanions -notcontains (Get-EfesLfHash $itemBefore))) { return $false }
        }
        $fileUpdates += [pscustomobject]@{ Destination = $item.FullName; Relative = "$Relative/$suffix"; Before = $itemBefore; Source = $expected.FullName }
    }
    $fileAdds = @()
    $checkedDirectories = @{}
    foreach ($file in $Files) {
        $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
        $fileRelative = "$Relative/$suffix"
        $target = Get-EfesProjectFilePath $root $fileRelative $checkedDirectories
        if ([IO.File]::Exists($target)) { continue }
        $fileAdds += [pscustomobject]@{ Destination = $target; Relative = $fileRelative; Source = $file.FullName }
    }
    if ($fileAdds.Count -eq 0 -and $fileUpdates.Count -eq 0) { return $false }
    $Writing.Value = $true
    Backup-EfesTxFile $tx $root @(($fileAdds + $fileUpdates) | ForEach-Object Relative)
    foreach ($u in $fileAdds) {
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($u.Destination))
        [IO.File]::Copy($u.Source, $u.Destination, $false)
        $writtenPaths.Add($u.Relative)
    }
    foreach ($u in $fileUpdates) {
        Update-ProjectText $u.Destination $u.Before ([IO.File]::ReadAllText($u.Source)) $u.Relative
    }
    if ($entry) { $updated.Add($Relative) } else { $added.Add($Relative) }
    return $true
}

function Add-ProjectSkill($Skill, [string] $Relative) {
    $compId = "skill:$($Skill.Name)"
    if ($excludedSet.Contains($compId)) { return }
    if ($deleted -contains $Relative -or $deleted -like "$Relative/*") { $conflicts.Add($Relative); return }
    $writing = $false
    try {
        $destination = Resolve-ProjectPath $Relative
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $true
        $files = $catalog[$compId].SourceFiles
        if ($item) {
            if (Update-EfesSkill $Skill $item $Relative $files ([ref]$writing)) { return }
            $checkedDirectories = @{}
            foreach ($file in $files) {
                $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
                $installedPath = Get-EfesProjectFilePath $root "$Relative/$suffix" $checkedDirectories
                if (-not [IO.File]::Exists($installedPath) -or
                    -not (Test-SameSkillFile $installedPath $file $catalog[$compId].Files["$Relative/$suffix"])) {
                    $conflicts.Add($Relative)
                    return
                }
            }
            $preserved.Add($Relative)
            return
        }
        $writing = $true
        $paths = @(foreach ($file in $files) { "$Relative/" + $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/') })
        Backup-EfesTxFile $tx $root $paths
        $stage = Join-Path $tx.Dir ('skill-' + [Guid]::NewGuid().ToString('N'))
        $null = [IO.Directory]::CreateDirectory($stage)
        try {
            foreach ($file in $files) {
                $suffix = $file.FullName.Substring($Skill.FullName.Length + 1)
                $target = Join-Path $stage $suffix
                $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $target))
                [IO.File]::Copy($file.FullName, $target, $false)
            }
            $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
            [IO.Directory]::Move($stage, $destination)
            $writtenPaths.AddRange([string[]]$paths)
        } finally {
            Remove-StagingFolder $stage
        }
        $added.Add($Relative)
    } catch {
        if ($writing) { throw }
        Write-Verbose $_.Exception.Message
        $conflicts.Add($Relative)
    }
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
    return ($nodes -is [array] -and $nodes.Length -gt 0 -and -not [string]::IsNullOrWhiteSpace([string] $nodes[0].id))
}

function Initialize-Graphify {
    $executable = Get-EfesGraphify
    $status = 'available'
    if (-not $executable) {
        if (-not $InstallGraphify) {
            return [pscustomobject]@{ Status = 'missing'; Reason = 'Graphify is missing.'; NextAction = 'Offer to install the standalone Graphify CLI.'; Executable = $null }
        }
        $manager = Get-EfesPackageManager
        if (-not $manager) {
            return [pscustomobject]@{ Status = 'unavailable'; Reason = 'No supported package manager is available.'; NextAction = 'Install uv or pipx, then retry with consent.'; Executable = $null }
        }

        $ErrorActionPreference = 'SilentlyContinue'
        $arguments = if ([IO.Path]::GetFileNameWithoutExtension($manager.Name) -eq 'uv') { @('tool', 'install', 'graphifyy') } else { @('install', 'graphifyy') }
        try {
            $null = & $manager.Source @arguments 2>&1
            if ($LASTEXITCODE -eq 0) { $executable = Get-EfesGraphify }
        } catch { Write-Verbose $_.Exception.Message }
        $status = 'installed'
    }

    if ($executable -and (Invoke-EfesGraphify $executable @('--version')).ExitCode -eq 0) {
        return [pscustomobject]@{ Status = $status; Reason = 'Graphify CLI verified.'; NextAction = $null; Executable = $executable }
    }
    [pscustomobject]@{ Status = 'failed'; Reason = 'Graphify CLI could not be verified.'; NextAction = 'Check the package manager result and Graphify executable.'; Executable = $null }
}

function Initialize-CodeMap($Cli) {
    $pending = { param($Reason, $Next) [pscustomobject]@{ Status = 'pending'; Reason = $Reason; NextAction = $Next } }
    if (-not $Cli.Executable) { return & $pending $Cli.Reason $Cli.NextAction }
    try {
        if ($gitWorktree) {
            if ($deleted -contains 'graphify-out' -or ($deleted -like 'graphify-out/*') -or (& $git.Source -C $root ls-files -- graphify-out/)) {
                return & $pending 'The generated output path contains tracked changes.' 'Review the tracked graphify-out files before building a map.'
            }
            & $git.Source -C $root check-ignore --quiet --no-index -- graphify-out/
            if ($LASTEXITCODE -ne 0) {
                return & $pending 'Git can stage the generated map.' 'Exclude /graphify-out/ using the project ignore rules, then apply Efes again.'
            }
        }

        $null = Repair-EfesInterruptedMapSwap $root
        $output = Get-ProjectItem 'graphify-out'
        Assert-RegularItem $output $true
        if ($output) {
            $existing = Get-EfesMapFiles $output.FullName $root
            if ($existing -and (Test-GraphNodes $existing.Graph.FullName)) {
                return [pscustomobject]@{ Status = 'existing'; Reason = 'Project map preserved.'; NextAction = 'Refresh the map before use if its freshness is unknown.' }
            }
            return & $pending 'An existing Graphify output folder has no usable map.' 'Inspect the project output and retry the map build.'
        }

        $stage = Join-Path $root ('.efes-map-stage-' + [Guid]::NewGuid().ToString('N'))
        $null = [IO.Directory]::CreateDirectory($stage)
        try {
            Push-Location -LiteralPath $root
            try {
                $build = Invoke-EfesGraphify $Cli.Executable @('extract', '.', '--code-only', '--out', $stage) @{ GRAPHIFY_OUT = 'graphify-out' }
                $exitCode = $build.ExitCode
            } finally { Pop-Location }
            $stagedOut = Join-Path $stage 'graphify-out'
            $stagedMap = Get-EfesMapFiles $stagedOut $root
            if ($exitCode -ne 0 -or -not $stagedMap -or -not (Test-GraphNodes $stagedMap.Graph.FullName)) {
                return & $pending 'Graphify produced no usable graph.' 'Check for supported source files and retry setup when code is available.'
            }
            $cliVersion = Get-EfesGraphifyVersion $Cli.Executable
            if ($cliVersion) {
                Write-EfesIndexState $stagedOut $cliVersion (Get-EfesIndexConfigHash $root) (Get-EfesIndexSnapshot $root)
            }
            [IO.Directory]::Move($stagedOut, (Join-Path $root 'graphify-out'))
            return [pscustomobject]@{ Status = 'ready'; Reason = 'A local code map was built.'; NextAction = 'Refresh it incrementally with Update-CodeMap.ps1 after source changes.' }
        } finally {
            Remove-StagingFolder $stage
        }
    } catch {
        Write-Verbose $_.Exception.Message
        return & $pending 'Graphify setup could not read or write its output safely.' 'Inspect graphify-out and run the code map skill when the path is ready.'
    }
}

$tx = Start-EfesTransaction $root -CheckWriteAccess:$Bootstrap
$txRolledBack = $false
try {
    if ([string]::IsNullOrWhiteSpace($Goal)) { $Goal = 'Confirm the project goal with the user.' }
    Add-ProjectFile 'docs/memory/context.md' "# Context`n`n$Goal`n"
    Add-ProjectFile 'docs/memory/progress.md' "# Progress`n`nSetup started.`n`nNext action: Choose the first useful step toward the goal.`n"
    Add-ProjectFile 'docs/memory/decisions.md' "# Decisions`n`nRecord decisions here when they affect future work.`n"
    $founderEnabled = if ($DisableFounder) { 'false' } else { 'null' }
    $projectProfileJson = "{`n  `"schemaVersion`": 1,`n  `"intent`": `"$ProjectIntent`",`n  `"founder`": {`n    `"enabled`": $founderEnabled,`n    `"domain`": null`n  }`n}`n"
    if (-not $profileConflict) { Add-ProjectFile $profilePath $projectProfileJson }
    Add-ProjectFile '.gitignore' "/graphify-out/`n/docs/memory/checkpoints/`n/.efes-update-*/`n"
    if (-not $excludedSet.Contains('skill:efes-code-map')) {
        Add-ProjectFile '.graphifyignore' (((Get-EfesDefaultIgnoreLines) -join "`n") + "`n")
    }
    Add-ProjectFile 'docs/efes/ponytail-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $contentSource 'skills/licenses/ponytail.txt')))
    Add-ProjectFile 'docs/efes/superpowers-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $contentSource 'skills/superpowers/LICENSE')))

    foreach ($skill in $skills) {
        foreach ($layout in @('.agents/skills', '.claude/skills')) {
            Add-ProjectSkill $skill "$layout/$($skill.Name)"
        }
    }

    $queryReady = @('.agents/skills/efes-code-map', '.claude/skills/efes-code-map') |
        Where-Object { $added.Contains($_) -or $updated.Contains($_) -or $preserved.Contains($_) }
    foreach ($name in @('AGENTS.md', 'CLAUDE.md')) {
        Set-ProjectInstructions $name
    }

    # Maintain docs/efes/manifest.json only when missing or state changed (preserves repeat-run no-op).
    if (-not $codexProfile) {
        $projFile = $null
        try { $projFile = Get-EfesProjectFilePath $root $profilePath } catch { Write-Verbose $_.Exception.Message }
        $projParsed = if ([IO.File]::Exists($projFile)) { ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($projFile)) }
        $effectiveIntent = if ($projParsed -and $projParsed.intent) { [string]$projParsed.intent } else { $ProjectIntent }
        $effectiveFounder = if ($projParsed -and $projParsed.founder) { $projParsed.founder.enabled } elseif ($DisableFounder) { $false }
    }

    $prevExclusions = if ($existingManifest -and $existingManifest.profile -and $existingManifest.profile.excludedComponents) {
        (@($existingManifest.profile.excludedComponents) | Sort-Object) -join ','
    } else { '' }
    $currExclusions = $requestedExclusions -join ','
    $receiptProfile = [ordered]@{
        projectIntent = $effectiveIntent
        founderEnabled = $effectiveFounder
        excludedComponents = $requestedExclusions
    }
    $wiringChanged = $false
    if ($codexProfile) {
        $receiptProfile.wiring = 'codex-v1'
        $receiptProfile.graphifyEnabled = $graphifyEnabled
        $receiptProfile.policyExcludedComponents = $policyExclusions
        $wiringChanged = $existingManifest.profile.wiring -cne $receiptProfile.wiring -or
            $existingManifest.profile.graphifyEnabled -cne $graphifyEnabled -or
            ($existingManifest.profile.policyExcludedComponents -join ',') -cne ($policyExclusions -join ',')
    }
    $manifestNeedsWrite = ($null -eq $existingManifest) -or ($added.Count -gt 0) -or ($updated.Count -gt 0) -or
        ($prevExclusions -cne $currExclusions) -or $wiringChanged -or
        ($existingManifest.profile.projectIntent -cne $effectiveIntent) -or
        ($existingManifest.profile.founderEnabled -cne $effectiveFounder) -or
        ($existingManifest.upstream.commit -cne $upstream.Commit) -or
        ($existingManifest.upstream.version -cne $plan.TargetVersion) -or
        ($existingManifest.upstream.channel -cne $upstream.Channel) -or
        ($existingManifest.upstream.ref -cne $upstream.ResolvedRef) -or
        ($existingManifest.upstream.repository -cne $upstream.Repository)

    if ($manifestNeedsWrite -and ($deleted -notcontains 'docs') -and ($deleted -notcontains 'docs/efes') -and ($deleted -notcontains 'docs/efes/manifest.json')) {
        $manifestTarget = $null
        try {
            $manifestTarget = Resolve-ProjectPath 'docs/efes/manifest.json'
            Assert-RegularItem (Get-ProjectItem 'docs/efes/manifest.json') $false
        } catch {
            if ($codexProfile) { throw }
            $manifestTarget = $null
            $conflicts.Add('docs/efes/manifest.json')
        }
        if ($manifestTarget) {
        $prevComps = if ($existingManifest) { Get-EfesObjectMap $existingManifest.components } else { @{} }
        $newComps = [ordered]@{}
        if (-not $codexProfile -and -not $queryReady) {
            $catalog['instructions:AGENTS.md'].Files['AGENTS.md'] = Get-EfesLfHash $agentsWithoutQuery
        }
        $checkedDirectories = @{}
        foreach ($id in $catalog.Keys) {
            if ($excludedSet.Contains($id)) { continue }
            $comp = $catalog[$id]
            $upFiles = Get-EfesObjectMap $comp.Files
            $allMatch = $true
            foreach ($p in $upFiles.Keys) {
                try { $full = Get-EfesProjectFilePath $root $p $checkedDirectories } catch { $allMatch = $false; break }
                if (-not [IO.File]::Exists($full) -or ((Get-EfesFileLfHash $full) -cne $upFiles[$p])) {
                    $allMatch = $false
                    break
                }
            }
            if ($allMatch) {
                $newComps[$id] = [ordered]@{ ownership = $comp.Ownership; version = $plan.TargetVersion; files = $comp.Files }
            } elseif ($prevComps.ContainsKey($id)) {
                $newComps[$id] = $prevComps[$id]
            }
        }
        foreach ($oldId in ($prevComps.Keys | Sort-Object)) {
            if (-not $newComps.Contains($oldId) -and $prevComps[$oldId].ownership -eq 'managed') {
                $newComps[$oldId] = $prevComps[$oldId]
            }
        }
        $manifestObj = [ordered]@{
            schemaVersion = 1
            upstream = [ordered]@{
                repository = $upstream.Repository
                channel = $upstream.Channel
                ref = $upstream.ResolvedRef
                version = $plan.TargetVersion
                commit = $upstream.Commit
            }
            profile = $receiptProfile
            components = $newComps
        }
        Backup-EfesTxFile $tx $root 'docs/efes/manifest.json'
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($manifestTarget))
        Write-EfesJsonFile $manifestTarget $manifestObj
        $writtenPaths.Add('docs/efes/manifest.json')
        }
    }

    Test-EfesPostApplySmoke $root $writtenPaths.ToArray()
    Complete-EfesTransaction $tx
} catch {
    $txRolledBack = $true
    Restore-EfesTransaction $tx $root
    throw
}

$graphifyExcluded = $excludedSet.Contains('skill:efes-code-map')
$cli = if ($graphifyExcluded) {
    [pscustomobject]@{ Status = 'excluded'; Reason = 'The effective project profile excludes the Graphify wrapper.'; NextAction = 'Review the project profile before enabling Graphify.'; Executable = $null }
} elseif ($codexProfile -and $queryReady -notcontains '.agents/skills/efes-code-map') {
    [pscustomobject]@{ Status = 'blocked'; Reason = 'The Codex Graphify wrapper could not be wired.'; NextAction = 'Resolve the reported Codex skill path conflict.'; Executable = $null }
} else { Initialize-Graphify }
$map = if ($graphifyExcluded) {
    [pscustomobject]@{ Status = 'excluded'; Reason = $cli.Reason; NextAction = $cli.NextAction }
} elseif ($codexProfile) {
    $nextMapAction = if ($cli.Executable) { 'Use the project-local code map skill when a map is needed.' } else { $cli.NextAction }
    [pscustomobject]@{ Status = 'pending'; Reason = 'The v1 profile builds or refreshes a map only on request.'; NextAction = $nextMapAction }
} else { Initialize-CodeMap $cli }
[pscustomobject]@{
    Status = 'ok'
    Mode = $effectiveMode
    Source = $sourceResult
    UpdatePlan = $plan
    Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $txRolledBack }
    Added = $added.ToArray()
    Updated = $updated.ToArray()
    Graphify = $cli
    Preserved = $preserved.ToArray()
    Conflicts = $conflicts.ToArray()
    Map = $map
}
} finally {
    if ($ownsLock) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
    if ($pinnedScratch) {
        $scratch = Get-Item -LiteralPath $pinnedScratch -Force -ErrorAction SilentlyContinue
        if ($scratch -and $scratch.PSIsContainer -and -not ($scratch.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
            (Resolve-Path -LiteralPath $pinnedScratch).ProviderPath -eq $pinnedScratch) {
            Remove-Item -LiteralPath $pinnedScratch -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
