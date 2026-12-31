[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Path,
    [string] $Goal,
    [ValidateSet('AGENTS.md', 'CLAUDE.md', 'GEMINI.md')][string[]] $AdoptRules = @(),
    [ValidateSet('Preserve', 'Merge', 'Overwrite')][string] $ResolveConflicts = 'Preserve',
    [ValidateSet('Standard','Minimal','Advanced','Product','Research','Legacy','Full')][string] $Profile,
    [ValidatePattern('^[0-9A-Fa-f]{64}$')][string] $ExpectedPlan,
    [hashtable] $Resolution = @{},
    [string[]] $IncludeComponents = @(),
    [ValidateSet('commercial_product', 'external_user_product', 'personal_internal', 'unknown')][string] $ProjectIntent = 'unknown',
    [switch] $DisableFounder,
    [ValidateSet('Apply', 'Check', 'Plan')][string] $Mode = 'Apply',
    [switch] $DryRun,
    [switch] $PruneExcluded,
    [switch] $Uninstall,
    [switch] $CheckUpstream,
    [ValidateSet('stable', 'main')][string] $Channel,
    [string] $Ref,
    [string] $UpstreamUrl,
    [ValidatePattern('\A[0-9a-f]{40}\z')][string] $ExpectedCommit,
    [switch] $Offline,
    [switch] $Bootstrap,
    [switch] $EnableEfesMap,
    [string[]] $ExcludeComponents = @(),
    [switch] $AllowBreaking
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
if ($Bootstrap -and (-not $ExpectedCommit -or -not $Offline -or $DryRun -or $Mode -ne 'Apply')) {
    throw 'Run the bootstrap with an approved local commit in Apply mode.'
}
$source = Split-Path -Parent $PSScriptRoot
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
$conflictDetails = [System.Collections.Generic.List[object]]::new()
$conflictDetailKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

$efesMarkerStart = '<!-- EFES:START -->'
$efesMarkerEnd = '<!-- EFES:END -->'
$efesGitIgnoreEntries = @('/docs/memory/checkpoints/', '/.efesmap/', '/.efes-update-*/')

function Add-EfesConflict(
    [string] $ConflictPath,
    [string] $Id,
    [string] $Kind,
    [string] $Reason,
    [string] $RecommendedAction,
    [string[]] $ResolvableWith,
    [switch] $SkipSummary
) {
    if (-not $SkipSummary -and -not $conflicts.Contains($ConflictPath)) {
        $conflicts.Add($ConflictPath)
    }
    $key = "$Kind|$Id|$ConflictPath"
    if ($conflictDetailKeys.Add($key)) {
        $conflictDetails.Add([pscustomobject]@{
            Id = $Id
            Path = $ConflictPath
            Kind = $Kind
            Reason = $Reason
            RecommendedAction = $RecommendedAction
            ResolvableWith = @($ResolvableWith)
        })
    }
}

function Get-EfesNewline([string] $Text) {
    if ($Text.Contains("`r`n")) { return "`r`n" }
    if ($Text.Contains("`n")) { return "`n" }
    if ($env:OS -eq 'Windows_NT') { return "`r`n" }
    return "`n"
}

function Get-EfesMissingGitIgnoreEntries([string] $Text) {
    $present = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($line in ($Text -split '\r?\n')) {
        $trimmed = $line.Trim()
        if ($trimmed) { $null = $present.Add($trimmed) }
    }
    $missing = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in $efesGitIgnoreEntries) {
        $unanchored = $entry.TrimStart('/')
        $noSlash = $entry.TrimEnd('/')
        $unanchoredNoSlash = $unanchored.TrimEnd('/')
        if (-not $present.Contains($entry) -and
            -not $present.Contains($unanchored) -and
            -not $present.Contains($noSlash) -and
            -not $present.Contains($unanchoredNoSlash)) {
            $missing.Add($entry)
        }
    }
    $missing.ToArray()
}

function Get-EfesMarkerBlockState([string] $Text) {
    $startMatches = @([regex]::Matches($Text, '(?m)^<!-- EFES:START -->[ \t]*\r?$'))
    $endMatches = @([regex]::Matches($Text, '(?m)^<!-- EFES:END -->[ \t]*\r?$'))
    if ($startMatches.Count -eq 0 -and $endMatches.Count -eq 0) {
        return [pscustomobject]@{ State = 'none'; StartIndex = -1; EndIndex = -1; Inner = '' }
    }
    if ($startMatches.Count -ne 1 -or $endMatches.Count -ne 1 -or $endMatches[0].Index -le $startMatches[0].Index) {
        return [pscustomobject]@{ State = 'malformed'; StartIndex = -1; EndIndex = -1; Inner = '' }
    }
    $m = [regex]::Match($Text, '(?ms)^<!-- EFES:START -->[ \t]*\r?\n(.*?)\r?\n<!-- EFES:END -->[ \t]*\r?$')
    if (-not $m.Success) {
        return [pscustomobject]@{ State = 'malformed'; StartIndex = -1; EndIndex = -1; Inner = '' }
    }
    [pscustomobject]@{
        State = 'valid'
        StartIndex = $m.Groups[1].Index
        EndIndex = $m.Groups[1].Index + $m.Groups[1].Length
        Inner = $m.Groups[1].Value
    }
}

function Merge-EfesMarkerContent([string] $Before, [string] $TemplateText) {
    $newline = Get-EfesNewline $Before
    $targetInner = ($TemplateText.Trim().TrimStart([char] 0xFEFF) -replace '\r\n', "`n")
    $targetFormatted = if ($newline -eq "`r`n") { $targetInner -replace "`n", "`r`n" } else { $targetInner }
    $markerState = Get-EfesMarkerBlockState $Before
    if ($markerState.State -eq 'malformed') {
        return [pscustomobject]@{ Status = 'malformed'; Text = $Before }
    }
    if ($markerState.State -eq 'valid') {
        $existingInner = ($markerState.Inner.Trim() -replace '\r\n', "`n")
        if ($existingInner -ceq $targetInner) {
            return [pscustomobject]@{ Status = 'unchanged'; Text = $Before }
        }
        $updatedText = $Before.Substring(0, $markerState.StartIndex) + $targetFormatted + $Before.Substring($markerState.EndIndex)
        return [pscustomobject]@{ Status = 'updated'; Text = $updatedText }
    }
    $block = $efesMarkerStart + $newline + $targetFormatted + $newline + $efesMarkerEnd + $newline
    $separator = if ([string]::IsNullOrEmpty($Before)) { '' }
                 elseif ($Before.EndsWith("$newline$newline")) { '' }
                 elseif ($Before.EndsWith("`n")) { $newline }
                 else { "$newline$newline" }
    [pscustomobject]@{ Status = 'inserted'; Text = $Before + $separator + $block }
}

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
        ConflictDetails = @()
        Map = $null
    }
}
$contentSource = $upstream.SourceRoot
if ($upstream.PinVerified) {
    $recovery = Repair-EfesInterruptedUpdate $root -InspectOnly:($effectiveMode -ne 'Apply') -CheckWriteAccess:$Bootstrap
}

$knownLegacyAgentsHashes = @(
    'FFBC95CCEA03B90C7EB16063A6E6FF1BC82D0BF7D961973CB97FE57A3CEC1F1C',
    '869DBBFD92E86996D73475FB42A4BC2F194F757EBF81855E8458D41FB3D2EE4C',
        '5B15EAC5F4C120A8669837723556892827B284EA511E7A611AA7143612C05728',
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
    'C17270E6A9ECF5EE142EF8B504261F6E3770A18E0BE068D0F47502C2DF30AD33',
    '07005D9F53341B1884FF48D352D049C7F6DCDB65125644F2B23D449253816742',
    '1225E274FE1B9BC84DE765625F192612C7F2855C65EC2F55E887B14BCA80C0C7'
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
        'C1D30ACFFCE9124E6CAF416B4ABBF68B781536E03012349D113CA236EAEBD9DB',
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
        'A1FFB0CCD74FBA0944AB80D8C150BD62B66BF045FDA7DDCAA0C317BC7B015055',
        '07AF31B37CE4BC3F0A205DF45A2BEAD8E1200B20F1CBB1D930E2AEE2DC9A5C5E',
        'B0E203ED71939B6FB7199A9A8A7F0FF86223F1D0BEED08B1A3FC12EB5895055B',
        '84ABAC4F57F5C92B0ED0F358F7ACD737D0F47C9E6472DE569359A49DC875694C'
    )
}
$knownLegacyCompanionHashes = @{
    'smart-routing' = @{
        'ant.mjs' = @('FBD8E73F307C3CEB25F861CB0C8D4EDD627824B4EFF91DA18CD33C7CBD3923D2')
        'office-routes.json' = @('44D1F1F247FE6DB9D99FF25618F51B1E7C8EBCD0B943E0939E1F32E294D5655B')
        'Start-Session.ps1' = @('465D83183E74D2387C311366D71577B72F34B2485B78F7C6CAA19AF9D9F9D448')
    }
    'efes-code-map' = @{
        'Query-CodeMap.ps1' = @(
        '8DFDA8E494DA4F622D8C40EF108749A5945B4B7EC52EEFC1D24579274BE0F2C7',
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
$queryRule = $agentsTemplate -split '\r?\n' | Where-Object { $_ -like 'On the first prompt each local day,*efes-code-map*' } | Select-Object -First 1
$agentsWithoutQuery = if ($queryRule) { $agentsTemplate.Replace($queryRule, '').TrimEnd() + "`n" } else { $agentsTemplate }
$existingManifest = Read-EfesHostManifest $root
$codexProfile = $Bootstrap -or $existingManifest.profile.wiring -eq 'codex-v1'
$requestedExclusions = @((@($existingManifest.profile.excludedComponents) + @($ExcludeComponents)) |
    Where-Object { $_ -and $_ -notin $IncludeComponents } | Sort-Object -Unique)
if ($IncludeComponents | Where-Object { $_ -in $ExcludeComponents }) { throw 'A component cannot be included and excluded.' }
$validIds = @($skills | ForEach-Object { "skill:$($_.Name)" }) + @('instructions:AGENTS.md','instructions:CLAUDE.md','instructions:GEMINI.md')
foreach ($id in @($Resolution.Keys) + $IncludeComponents) {
    if ($id -notin $validIds) { throw "Unknown component: $id" }
    if ($Resolution.ContainsKey($id) -and $Resolution[$id] -notin @('Merge','Overwrite','Preserve')) { throw "Invalid resolution for $id" }
}
if ($codexProfile -and ($Profile -or $IncludeComponents)) { throw 'Pinned bootstrap uses its own profile.' }
if (!$Profile) {
    $Profile = if ($existingManifest.profile.installProfile) { $existingManifest.profile.installProfile }
        elseif ($existingManifest -or $codexProfile) { 'Full' } else { 'Standard' }
}
$explicitSkills = @((@($existingManifest.profile.includedComponents) + $IncludeComponents) | Where-Object { $_ -and $_ -notin $requestedExclusions } | Sort-Object -Unique)
$policyExclusions = @()
$installedAgents = $agentsTemplate
$profilePath = 'docs/memory/project.json'
$profileConflict = $false
$projectSettings = $null
if ($codexProfile) {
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
        $errKind = if ($deleted -contains 'docs' -or $deleted -contains 'docs/memory' -or $deleted -contains $profilePath) { 'tracked_deletion' }
                   elseif ($_.Exception.Message -match 'Incompatible path|Invalid project path') { 'incompatible_path' }
                   else { 'invalid_json' }
        $errAction = if ($errKind -eq 'tracked_deletion') { 'Restore or commit the tracked deletion before retrying.' }
                     elseif ($errKind -eq 'incompatible_path') { 'Replace the symlink or non-file path with a regular file.' }
                     else { 'Repair or remove invalid JSON in docs/memory/project.json and re-run.' }
        Add-EfesConflict $profilePath "file:$profilePath" $errKind $_.Exception.Message $errAction @('Manual')
        Write-Verbose $_.Exception.Message
    }

    $efesmapEnabled = if ($PSBoundParameters.ContainsKey('EnableEfesMap')) { [bool]$EnableEfesMap }
                      else { $existingManifest.profile.efesmapEnabled -ne $false }
    $founderEligible = $effectiveIntent -eq 'commercial_product' -and $projectSettings.founder.enabled -ne $false
    if ($DisableFounder -and $requestedExclusions -notcontains 'skill:founder') {
        $requestedExclusions = @($requestedExclusions + 'skill:founder' | Sort-Object)
    }
    $effectiveFounder = $founderEligible -and $requestedExclusions -notcontains 'skill:founder'
    $policyExclusions = @(if (-not $efesmapEnabled) { 'skill:efes-code-map' }; if (-not $founderEligible) { 'skill:founder' })

    $selectionRule = 'Before selecting an EFES skill, read only the profile in `docs/efes/manifest.json`. Skip IDs in `excludedComponents` or `policyExcludedComponents`.'
    $renderedRules = if ($efesmapEnabled -and $requestedExclusions -notcontains 'skill:efes-code-map') { $agentsTemplate } else { $agentsWithoutQuery }
    $installedAgents = ($renderedRules -replace '\r\n', "`n") -replace '\n{3,}', "`n`n"
    $installedAgents = $installedAgents -replace '\A([^\n]+)', "`$1`n`n$selectionRule"
    if (-not $effectiveFounder) { $installedAgents = $installedAgents.Replace(', eligible product/Founder reviews', '') }
} elseif ($PSBoundParameters.ContainsKey('EnableEfesMap')) {
    throw 'Select -EnableEfesMap through the approved v1 bootstrap or an existing v1 installation.'
}

if (!$codexProfile -and $Profile -ne 'Full') {
    $enabled = @('smart-routing','efes-code-map')
    switch ($Profile) {
        Minimal { $enabled = @() }
        Legacy { $enabled = @('smart-routing','starter-check') }
        Research { $enabled += @('wrap-session','verification-before-completion') }
        Advanced { $enabled += @('systematic-debugging','test-driven-development','verification-before-completion','starter-check') }
        Product { $enabled += @('design-chief','frontend-design','founder','webapp-testing') }
        Standard {}
        default { throw 'Invalid stored installation profile.' }
    }
    $policyExclusions = @(foreach ($s in $skills) {
        if ($s.Name -notin $enabled -and "skill:$($s.Name)" -notin $explicitSkills) { "skill:$($s.Name)" }
    })
}
$effectiveExclusions = @($requestedExclusions + $policyExclusions | Sort-Object -Unique)
if (!$codexProfile) {
    $lines = @('# Project instructions', 'Read docs/memory/context.md and docs/memory/progress.md on resume. Verify assumptions against current source. Record decisions and next steps in docs/memory/.')
    if ('skill:smart-routing' -notin $effectiveExclusions) {
        $lines += 'At the start of a fresh session run & ''.agents/skills/smart-routing/Start-Session.ps1'' when available. Verify stale checkpoints. Use smart-routing when relevant.'
    }
    $lines += 'Follow existing project language, tooling and test conventions. Preserve custom rules and local edits. Never store secrets. Commit or publish only when asked.'
    $lines += 'Use available skills only. Check docs/efes/manifest.json for excludedComponents and policyExcludedComponents. Skip excluded skills. The main agent decides whether permitted delegation helps.'
    $agentsWithoutQuery = ($lines -join "`n`n") + "`n"
    if ('skill:efes-code-map' -notin $effectiveExclusions -and $queryRule) { $lines += $queryRule }
    if ($Profile -ne 'Full' -or 'skill:smart-routing' -in $effectiveExclusions) {
        $installedAgents = ($lines -join "`n`n") + "`n"
    } else {
        $agentsWithoutQuery = $agentsTemplate.Replace($queryRule, '').TrimEnd() + "`n"
    }
}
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
if (($PruneExcluded -or $Uninstall) -and (!$existingManifest -or $codexProfile)) {
    throw 'Removal requires a portable installation receipt.'
}
if (($PruneExcluded -or $Uninstall) -and $effectiveMode -eq 'Apply' -and !$ExpectedPlan) {
    throw 'Preview removal with -DryRun first and supply -ExpectedPlan.'
}
if ($plan.Compatible -and !$Uninstall) {
    foreach ($item in $plan.Items) {
        if ($item.State -eq 'excluded') {
            foreach ($path in $item.PresentPaths) {
                if ($PruneExcluded -and $item.Id -like 'skill:*' -and $path -in $existingManifest.createdFiles -and
                    $existingManifest.components.($item.Id).files.$path -ceq (Get-EfesFileLfHash (Get-EfesProjectFilePath $root $path))) { continue }
                Add-EfesConflict $path $item.Id 'excluded_present' `
                    'Excluded component still has files on disk.' `
                    'Remove excluded files manually or remove the exclusion via manifest/flags.' `
                    @('ExcludeComponents', 'Preserve')
            }
        }
    }
}


function Add-EfesPlanConflictDetails {
    foreach ($item in $plan.Items) {
        if ($item.State -notin @('locally_modified', 'unknown', 'obsolete', 'incompatible', 'excluded')) { continue }
        if ($item.State -eq 'excluded') {
            if (-not $codexProfile) { continue }
            foreach ($p in $item.PresentPaths) {
                Add-EfesConflict $p $item.Id 'excluded_present' `
                    'Excluded component still has files on disk.' `
                    'Remove excluded files manually or remove the exclusion via manifest/flags.' `
                    @('ExcludeComponents', 'Preserve') -SkipSummary
            }
            continue
        }
        $isInstruction = $item.Id -like 'instructions:*'
        $itemPath = if ($isInstruction) { $item.Id.Substring(13) }
                    elseif ($item.Paths -and $item.Paths.Count -gt 0) { $item.Paths[0] }
                    else { $item.Id }
        if ($isInstruction) {
            $ruleName = $item.Id.Substring(13)
            if ($item.Reason -match 'Incompatible path|Invalid project path') {
                Add-EfesConflict $ruleName $item.Id 'incompatible_path' $item.Reason `
                    'Replace the symlink or incompatible path with a regular file.' @('Manual') -SkipSummary
                continue
            }
            if ($deleted -contains $ruleName) {
                Add-EfesConflict $ruleName $item.Id 'tracked_deletion' "Tracked path '$ruleName' is deleted in Git." `
                    'Restore or commit the tracked deletion before retrying.' @('Manual') -SkipSummary
                continue
            }
            if ($ruleName -eq 'AGENTS.md' -and (Test-Path -LiteralPath (Join-Path $root 'AGENTS.md') -PathType Leaf)) {
                try {
                    $aText = $utf8.GetString([IO.File]::ReadAllBytes((Join-Path $root 'AGENTS.md')))
                    $mState = Get-EfesMarkerBlockState $aText
                    if ($mState.State -eq 'valid') {
                        $expectedAgents = if (-not $codexProfile -and $excludedSet.Contains('skill:efes-code-map')) {
                            $agentsWithoutQuery
                        } else {
                            $installedAgents
                        }
                        $expectedInner = ($expectedAgents.Trim().TrimStart([char] 0xFEFF) -replace '\r\n', "`n")
                        $actualInner = ($mState.Inner.Trim() -replace '\r\n', "`n")
                        if ($actualInner -ceq $expectedInner -and -not $codexProfile) { continue }
                    }
                    if ($mState.State -eq 'malformed' -and $ResolveConflicts -eq 'Merge') {
                        Add-EfesConflict $ruleName $item.Id 'existing_custom_rules' `
                            'AGENTS.md has malformed EFES marker tags.' `
                            'Fix the EFES:START / EFES:END markers manually or run with -ResolveConflicts Overwrite.' `
                            @('Overwrite', 'Preserve', 'Manual') -SkipSummary
                        continue
                    }
                } catch { }
            }
            if ($ruleName -eq 'CLAUDE.md' -and (Test-Path -LiteralPath (Join-Path $root 'CLAUDE.md') -PathType Leaf)) {
                try {
                    $cText = $utf8.GetString([IO.File]::ReadAllBytes((Join-Path $root 'CLAUDE.md')))
                    if ($cText.Trim().TrimStart([char] 0xFEFF) -cmatch '(?m)^@(?:\./)?AGENTS\.md[ \t]*\r?$') { continue }
                } catch { }
            }
            if ($ResolveConflicts -in @('Merge', 'Overwrite')) { continue }
            $kind = 'existing_custom_rules'
            $action = if ($ruleName -eq 'AGENTS.md') {
                'Run with -ResolveConflicts Merge to append an idempotent <!-- EFES:START --> block while keeping existing rules.'
            } else {
                'Run with -ResolveConflicts Merge to append @AGENTS.md while keeping existing rules.'
            }
            Add-EfesConflict $ruleName $item.Id $kind $item.Reason $action @('Merge', 'Overwrite', 'Preserve') -SkipSummary
            continue
        }

        if ($item.State -eq 'obsolete') {
            Add-EfesConflict $itemPath $item.Id 'obsolete_component' $item.Reason `
                'Review the obsolete component and remove manually if no longer needed.' @('Manual', 'Preserve') -SkipSummary
            continue
        }
        if ($item.State -eq 'incompatible') {
            Add-EfesConflict $itemPath $item.Id 'incompatible_path' $item.Reason `
                'Check version/schema compatibility or pass -AllowBreaking after reviewing migration notes.' @('Manual') -SkipSummary
            continue
        }
        if ($item.Reason -match 'Incompatible path|Invalid project path') {
            Add-EfesConflict $itemPath $item.Id 'incompatible_path' $item.Reason `
                'Replace the symlink or incompatible path with a regular file/directory.' @('Manual') -SkipSummary
            continue
        }
        if ($ResolveConflicts -eq 'Overwrite' -and $item.Id -like 'skill:*') { continue }
        $skillName = if ($item.Id -like 'skill:*') { $item.Id.Substring(6) } else { $item.Id }
        $skillRel = if ($item.Paths -and $item.Paths.Count -gt 0 -and $item.Paths[0] -match '^(\.(?:agents|claude)/skills/[^/]+)') {
            $Matches[1]
        } else { $itemPath }
        $sKind = if ($item.State -eq 'locally_modified') { 'locally_modified_skill' } else { 'unknown_skill' }
        $sAction = "Run with -ResolveConflicts Overwrite to replace with backup, or exclude '$($item.Id)' via -ExcludeComponents."
        Add-EfesConflict $skillRel $item.Id $sKind $item.Reason $sAction @('Overwrite', 'ExcludeComponents', 'Preserve') -SkipSummary
    }

    if ($deleted.Count -gt 0) {
        foreach ($id in $catalog.Keys) {
            if ($id -notlike 'skill:*' -or $excludedSet.Contains($id)) { continue }
            $skillName = $id.Substring(6)
            foreach ($layout in @('.agents/skills', '.claude/skills')) {
                $skillRel = "$layout/$skillName"
                $missingTracked = @($deleted -like "$skillRel/*" | Where-Object { $catalog[$id].Files.Contains($_) })
                if ($deleted -contains $skillRel -or $missingTracked.Count -gt 0) {
                    Add-EfesConflict $skillRel $id 'tracked_deletion' "Tracked skill path '$skillRel' has deletions in Git." `
                        'Restore or commit the tracked deletion before retrying.' @('Manual') -SkipSummary
                }
            }
        }
    }
}



if (-not $plan.Compatible) {
    Add-EfesPlanConflictDetails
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
        ConflictDetails = $conflictDetails.ToArray()
        Map = $null
    }
}

$tx = $null
$operations = [ordered]@{}
$prune = [System.Collections.Generic.List[string]]::new()
$writtenPaths = [System.Collections.Generic.List[string]]::new()

function Get-BytesHash([byte[]] $Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-', '') }
    finally { $sha.Dispose() }
}

function Add-Operation([string] $Relative, [byte[]] $Bytes, [switch] $Delete) {
    $full = Get-EfesProjectFilePath $root $Relative
    $before = Get-EfesRecoveryHash $full
    $after = if ($Delete) { '' } else { Get-BytesHash $Bytes }
    if ($operations.Contains($Relative)) { throw "Repeated operation: $Relative" }
    $action = if ($Delete) { 'delete' } elseif ($before) { 'replace' } else { 'create' }
    $operations[$Relative] = [pscustomobject]@{
        Data = $Bytes
        Change = [pscustomobject]@{ Path = $Relative; Action = $action; Before = $before; After = $after }
    }
}

function Assert-Original($Change) {
    $full = Get-EfesProjectFilePath $root $Change.Path
    $actual = Get-EfesRecoveryHash $full
    if ($actual -cne $Change.Before) { throw "File changed during setup: $($Change.Path)" }
}

function Invoke-Operations {
    foreach ($change in $filePlan) { Assert-Original $change }
    Backup-EfesTxFile $tx $root @($filePlan | ForEach-Object Path)
    foreach ($change in $filePlan) {
        Assert-Original $change
        $full = Get-EfesProjectFilePath $root $change.Path
        if ($change.Action -eq 'delete') { [IO.File]::Delete($full); continue }
        $dir = [IO.Path]::GetDirectoryName($full)
        $null = [IO.Directory]::CreateDirectory($dir)
        $temp = Join-Path $dir ('.efes-' + [guid]::NewGuid().ToString('N'))
        try {
            [IO.File]::WriteAllBytes($temp, $operations[$change.Path].Data)
            if ($change.Before) { [IO.File]::Replace($temp, $full, [NullString]::Value) }
            else { [IO.File]::Move($temp, $full) }
        } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
        $writtenPaths.Add($change.Path)
    }
    foreach ($relative in ($prune | Sort-Object Length -Descending)) {
        $directory = Get-EfesProjectFilePath $root $relative -Directory
        if ([IO.Directory]::Exists($directory) -and ![IO.Directory]::GetFileSystemEntries($directory).Length) {
            [IO.Directory]::Delete($directory)
        }
    }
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
    if ($deleted -contains $Relative) {
        Add-EfesConflict $Relative "file:$Relative" 'tracked_deletion' "Tracked path '$Relative' is deleted in Git." `
            'Restore or commit the tracked deletion before retrying.' @('Manual')
        return
    }
    try {
        $destination = Resolve-ProjectPath $Relative
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $false
        if ($item) { $preserved.Add($Relative); return }
    } catch {
        Write-Verbose $_.Exception.Message
        $k = if ($_.Exception.Message -match 'Tracked parent was removed') { 'tracked_deletion' } else { 'incompatible_path' }
        Add-EfesConflict $Relative "file:$Relative" $k $_.Exception.Message `
            'Replace the symlink or incompatible path with a regular file.' @('Manual')
        return
    }
    Add-Operation $Relative ($utf8.GetBytes($Text))
    $added.Add($Relative)
}

function Merge-ProjectGitIgnore {
    $relative = '.gitignore'
    if ($deleted -contains $relative) {
        Add-EfesConflict $relative 'file:.gitignore' 'tracked_deletion' "Tracked path '.gitignore' is deleted in Git." `
            'Restore or commit the tracked deletion before retrying.' @('Manual')
        return
    }
    $item = $null
    try {
        $destination = Resolve-ProjectPath $relative
        $item = Get-ProjectItem $relative
        Assert-RegularItem $item $false
    } catch {
        Write-Verbose $_.Exception.Message
        Add-EfesConflict $relative 'file:.gitignore' 'incompatible_path' $_.Exception.Message `
            'Ensure .gitignore is a regular file (not a symlink or directory).' @('Manual')
        return
    }
    if (-not $item) {
        Add-ProjectFile $relative (($efesGitIgnoreEntries -join "`n") + "`n")
        return
    }
    $writing = $false
    try {
        $before = $utf8.GetString([IO.File]::ReadAllBytes($item.FullName))
        $missing = @(Get-EfesMissingGitIgnoreEntries $before)
        if ($missing.Count -eq 0) {
            $preserved.Add($relative)
            return
        }
        if ($item.Attributes -band [IO.FileAttributes]::ReadOnly) {
            Add-EfesConflict $relative 'file:.gitignore' 'incompatible_path' '.gitignore is read-only and cannot be updated.' `
                'Make .gitignore writable or add /docs/memory/checkpoints/, /.efesmap/, and /.efes-update-*/ manually.' @('Manual')
            return
        }
        $newline = Get-EfesNewline $before
        $hasHeader = @($before -split '\r?\n' | Where-Object { $_.Trim() -ceq '# EFES' }).Count -gt 0
        $blockLines = if ($hasHeader) { @($missing) } else { @('# EFES') + @($missing) }
        $block = ($blockLines -join $newline) + $newline
        $separator = if ([string]::IsNullOrEmpty($before)) { '' }
                     elseif ($before.EndsWith("$newline$newline")) { '' }
                     elseif ($before.EndsWith("`n")) { $newline }
                     else { "$newline$newline" }
        $after = $before + $separator + $block
        $writing = $true
        Update-ProjectText $item.FullName $before $after $relative
        $updated.Add($relative)
    } catch [UnauthorizedAccessException], [IO.IOException], [Text.DecoderFallbackException] {
        if ($writing) { throw }
        Write-Verbose $_.Exception.Message
        Add-EfesConflict $relative 'file:.gitignore' 'incompatible_path' "Could not update .gitignore: $($_.Exception.Message)" `
            'Ensure .gitignore is a writable UTF-8 file and add /docs/memory/checkpoints/, /.efesmap/, and /.efes-update-*/.' @('Manual')
    } catch {
        if ($writing) { throw }
        Write-Verbose $_.Exception.Message
        Add-EfesConflict $relative 'file:.gitignore' 'incompatible_path' $_.Exception.Message `
            'Ensure .gitignore is a regular readable/writable UTF-8 file.' @('Manual')
    }
}

function Update-ProjectText([string] $Destination, [string] $Before, [string] $After, [string] $Relative = $null) {
    if ($utf8.GetString([IO.File]::ReadAllBytes($Destination)) -cne $Before) { throw 'The file changed during setup.' }
    Add-Operation $Relative ($utf8.GetBytes($After))
}

function Set-ProjectInstructions([string] $Name) {
    $compId = "instructions:$Name"
    if ($Resolution.ContainsKey($compId)) { $ResolveConflicts = $Resolution[$compId] }
    if ($excludedSet.Contains($compId)) { return }
    $item = Get-ProjectItem $Name
    if ($Name -eq 'AGENTS.md') {
        $template = $installedAgents
        $rule = $queryRule
        if (-not $codexProfile -and -not $queryReady -and -not $item) { Add-ProjectFile $Name $agentsWithoutQuery; return }
    } elseif ($Name -eq 'GEMINI.md') {
        if (-not $item -and ($deleted -notcontains $Name)) { return }
        $template = "# Efes repository instructions`n`nRead and follow [AGENTS.md](./AGENTS.md).`n"
        $shared = Get-ProjectItem 'AGENTS.md'
        if (!$operations.Contains("AGENTS.md") -and (-not $shared -or $shared.PSIsContainer -or ($shared.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
            Add-EfesConflict $Name $compId 'missing_dependency' 'AGENTS.md is missing or incompatible.' `
                'Install or repair AGENTS.md first.' @('Manual')
            return
        }
    } else {
        $template = [IO.File]::ReadAllText((Join-Path $contentSource "templates/project/$Name"))
        $shared = Get-ProjectItem 'AGENTS.md'
        if (!$operations.Contains("AGENTS.md") -and (-not $shared -or $shared.PSIsContainer -or ($shared.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
            Add-EfesConflict $Name $compId 'missing_dependency' 'AGENTS.md is missing or incompatible.' `
                'Install or repair AGENTS.md first.' @('Manual')
            return
        }
    }
    if (-not $item) {
        if ($deleted -contains $Name) {
            Add-EfesConflict $Name $compId 'tracked_deletion' "Tracked path '$Name' is deleted in Git." `
                'Restore or commit the tracked deletion before retrying.' @('Manual')
            return
        }
        Add-ProjectFile $Name $template
        return
    }
    if ($deleted -contains $Name) {
        Add-EfesConflict $Name $compId 'tracked_deletion' "Tracked path '$Name' is deleted in Git." `
            'Restore or commit the tracked deletion before retrying.' @('Manual')
        return
    }
    $writing = $false
    try {
        Assert-RegularItem $item $false
        $before = $utf8.GetString([IO.File]::ReadAllBytes($item.FullName))
        $trimmed = $before.Trim().TrimStart([char] 0xFEFF)
        $planItem = $planById[$compId]
        if ($Name -eq 'AGENTS.md') {
            $digest = Get-EfesLfHash $trimmed
            $currentHash = Get-EfesLfHash $before
            $next = if ($codexProfile -or $queryReady) { $template } else { $agentsWithoutQuery }
            $nextHash = Get-EfesLfHash $next
            $safeUpdate = $planItem -and $planItem.State -eq 'outdated'
            if ($codexProfile) {
                if ($currentHash -ceq $catalog[$compId].Files[$Name]) { $preserved.Add($Name); return }
                $baseHash = $existingManifest.components.'instructions:AGENTS.md'.files.'AGENTS.md'
                $safeUpdate = ($safeUpdate -and $currentHash -ceq $baseHash) -or
                    ($digest -cin @((Get-EfesLfHash $agentsTemplate.Trim()), (Get-EfesLfHash $agentsWithoutQuery.Trim())))
            }
            if (($knownLegacyAgentsHashes -contains $digest) -or $safeUpdate) {
                if ($currentHash -ceq $nextHash) { $preserved.Add($Name); return }
                $writing = $true
                Update-ProjectText $item.FullName $before $next $Name
                $updated.Add($Name)
                return
            }
            if ($currentHash -ceq $nextHash) { $preserved.Add($Name); return }

            if ($ResolveConflicts -eq 'Overwrite') {
                $writing = $true
                Update-ProjectText $item.FullName $before $next $Name
                $updated.Add($Name)
                return
            }

            $markerState = Get-EfesMarkerBlockState $before
            $ownedBlock = $markerState.State -eq 'valid' -and $existingManifest.blockHash -and (Get-EfesLfHash $markerState.Inner) -ceq $existingManifest.blockHash
            if ($existingManifest.blockHash -and !$ownedBlock -and $ResolveConflicts -eq 'Preserve') {
                Add-EfesConflict $Name $compId 'modified_block' 'The managed block was edited or removed.' 'Review local edits before merging.' @('Manual','Merge','Preserve')
                return
            }
            if ($ResolveConflicts -eq 'Merge' -or ($ownedBlock -and !$codexProfile)) {
                $merged = Merge-EfesMarkerContent $before $next
                if ($merged.Status -eq 'malformed') {
                    Add-EfesConflict $Name $compId 'existing_custom_rules' `
                        'AGENTS.md has malformed EFES marker tags.' `
                        'Fix the <!-- EFES:START --> / <!-- EFES:END --> markers manually or run with -ResolveConflicts Overwrite.' `
                        @('Overwrite', 'Preserve', 'Manual')
                    return
                }
                if ($merged.Status -eq 'unchanged') {
                    $preserved.Add($Name)
                    return
                }
                $writing = $true
                Update-ProjectText $item.FullName $before $merged.Text $Name
                $updated.Add($Name)
                return
            }

            # Preserve mode: recognize an already-merged matching marker block as idempotent no-op.
            if (-not $codexProfile -and $markerState.State -eq 'valid') {
                $expectedInner = ($next.Trim().TrimStart([char] 0xFEFF) -replace '\r\n', "`n")
                $actualInner = ($markerState.Inner.Trim() -replace '\r\n', "`n")
                if ($actualInner -ceq $expectedInner) { $preserved.Add($Name); return }
            }

            if ($codexProfile) {
                Add-EfesConflict $Name $compId 'existing_custom_rules' `
                    'Existing custom AGENTS.md differs from the EFES template.' `
                    'Run with -ResolveConflicts Merge to append an idempotent <!-- EFES:START --> block while preserving existing rules.' `
                    @('Merge', 'Overwrite', 'Preserve')
                return
            }
            if (-not $queryReady -or -not $rule -or ($before -split '\r?\n') -ccontains $rule) { $preserved.Add($Name); return }
            $known = $trimmed -ceq $agentsWithoutQuery.Trim()
            if (-not $known -and ($AdoptRules -notcontains $Name -or $before -match '(?i)\befesmap\b|efes-code-map')) {
                Add-EfesConflict $Name $compId 'existing_custom_rules' `
                    'Existing custom AGENTS.md does not match the EFES startup rules.' `
                    'Run with -ResolveConflicts Merge to append an idempotent <!-- EFES:START --> block while preserving existing rules.' `
                    @('Merge', 'Overwrite', 'Preserve')
                return
            }
        } else {
            $isGemini = ($Name -eq 'GEMINI.md')
            $rule = if ($isGemini) { 'Read and follow [AGENTS.md](./AGENTS.md).' } else { '@AGENTS.md' }
            $adoptedPattern = if ($isGemini) { '(?m)^(?:@(?:\./)?AGENTS\.md|Read and follow \[AGENTS\.md\]\(\./AGENTS\.md\)\.)[ \t]*\r?$' }
                              else { '(?m)^@(?:\./)?AGENTS\.md[ \t]*\r?$' }
            if ($trimmed -cmatch $adoptedPattern) { $preserved.Add($Name); return }
            if (-not $isGemini -and $planItem -and $planItem.State -eq 'outdated') {
                $writing = $true
                Update-ProjectText $item.FullName $before $template $Name
                $updated.Add($Name)
                return
            }
            if (-not $isGemini -and $ResolveConflicts -eq 'Overwrite') {
                if ((Get-EfesLfHash $before) -ceq (Get-EfesLfHash $template)) { $preserved.Add($Name); return }
                $writing = $true
                Update-ProjectText $item.FullName $before $template $Name
                $updated.Add($Name)
                return
            }
            if ($ResolveConflicts -eq 'Merge' -or ($isGemini -and $ResolveConflicts -eq 'Overwrite')) {
                $newline = Get-EfesNewline $before
                $separator = if ([string]::IsNullOrEmpty($before)) { '' }
                             elseif ($before.EndsWith("$newline$newline")) { '' }
                             elseif ($before.EndsWith("`n")) { $newline }
                             else { "$newline$newline" }
                $after = $before + $separator + $rule + $newline
                $writing = $true
                Update-ProjectText $item.FullName $before $after $Name
                $updated.Add($Name)
                return
            }
            $known = (-not $isGemini) -and ($trimmed -cmatch '\A# Project instructions\s+Read and follow \[AGENTS\.md\]\(\./AGENTS\.md\)\.\z')
            if (-not $known -and ($AdoptRules -notcontains $Name -or $before -match '(?i)\bAGENTS\.md\b|\befesmap\b')) {
                $opts = if ($isGemini) { @('Merge', 'Preserve') } else { @('Merge', 'Overwrite', 'Preserve') }
                Add-EfesConflict $Name $compId 'existing_custom_rules' `
                    "Existing custom $Name does not reference AGENTS.md." `
                    "Run with -ResolveConflicts Merge to append '$rule' while preserving existing text." `
                    $opts
                return
            }
        }

        if ($known) {
            $after = if ($Name -eq 'AGENTS.md') { $template } else { $before.Replace('Read and follow [AGENTS.md](./AGENTS.md).', $rule) }
        } else {
            $newline = if ($before.Contains([string] [char] 10) -and -not $before.Contains([string] [char] 13)) { [string] [char] 10 } else { [Environment]::NewLine }
            $separator = if ([string]::IsNullOrEmpty($before)) { '' }
                         elseif ($before.EndsWith("$newline$newline")) { '' }
                         elseif ($before.EndsWith("`n")) { $newline }
                         else { "$newline$newline" }
            $after = $before + $separator + $rule + $newline
        }
        $writing = $true
        Update-ProjectText $item.FullName $before $after $Name
        $updated.Add($Name)
    } catch {
        if ($writing) { throw }
        Write-Verbose $_.Exception.Message
        Add-EfesConflict $Name $compId 'incompatible_path' $_.Exception.Message `
            "Ensure $Name is a regular readable/writable UTF-8 file." @('Manual')
    }
}

function Test-SameSkillFile([string] $InstalledPath, $Original, [string] $UpstreamHash) {
    # Use the same text normalization and binary fallback as the update plan.
    (Get-EfesFileLfHash $InstalledPath) -ceq $UpstreamHash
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

    $retired = @()
    $fileUpdates = @()
    foreach ($item in $installed) {
        Assert-RegularItem $item $false
        $suffix = $item.FullName.Substring($Folder.FullName.Length + 1).Replace('\', '/')
        $expected = $Files | Where-Object { $_.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/') -ceq $suffix } | Select-Object -First 1
        if (-not $expected) {
            $known = $knownLegacyCompanionHashes[$Skill.Name]
            if ($known -and $suffix -in @('office-routes.json','ant.mjs') -and $known[$suffix] -contains (Get-EfesFileLfHash $item.FullName)) {
                $retired += "$Relative/$suffix"
                continue
            }
            return $false
        }
        if (Test-SameSkillFile $item.FullName $expected $catalog[$compId].Files["$Relative/$suffix"]) { continue }
        $isBinary = $false
        $itemBefore = $null
        $itemBytes = [IO.File]::ReadAllBytes($item.FullName)
        try {
            $itemBefore = $utf8.GetString($itemBytes)
        } catch [Text.DecoderFallbackException] {
            $isBinary = $true
        }
        if (-not $isBinary) {
            try {
                $null = $utf8.GetString([IO.File]::ReadAllBytes($expected.FullName))
            } catch [Text.DecoderFallbackException] {
                $isBinary = $true
            }
        }
        if (-not $manifestOutdated -and $suffix -cne 'SKILL.md') {
            $knownCompanions = if ($knownLegacyCompanionHashes.ContainsKey($Skill.Name)) {
                $skillLegacyMap = $knownLegacyCompanionHashes[$Skill.Name]
                if ($skillLegacyMap.ContainsKey($suffix)) { $skillLegacyMap[$suffix] } else { $skillLegacyMap[$item.Name] }
            } else { $null }
            $itemHash = if ($isBinary) { Get-EfesFileLfHash $item.FullName -Exact } else { Get-EfesLfHash $itemBefore }
            if (-not $knownCompanions -or ($knownCompanions -notcontains $itemHash)) { return $false }
        }
        $fileUpdates += [pscustomobject]@{ Destination = $item.FullName; Relative = "$Relative/$suffix"; Before = $itemBefore; BeforeBytes = $itemBytes; IsBinary = $isBinary; Source = $expected.FullName }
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
    if (-not $retired -and $fileAdds.Count -eq 0 -and $fileUpdates.Count -eq 0) { return $false }
    $Writing.Value = $true
    foreach ($old in $retired) { Add-Operation $old $null -Delete }
    foreach ($u in ($fileAdds + $fileUpdates)) { Add-Operation $u.Relative ([IO.File]::ReadAllBytes($u.Source)) }
    if ($entry) { $updated.Add($Relative) } else { $added.Add($Relative) }
    return $true
}

function Overwrite-EfesSkill($Skill, $Folder, [string] $Relative, $Files, [ref] $Writing) {
    $compId = "skill:$($Skill.Name)"
    # Verify no reparse points exist anywhere under the installed skill folder before touching it.
    $allEntries = @(Get-ChildItem -LiteralPath $Folder.FullName -Recurse -Force)
    foreach ($entry in $allEntries) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Incompatible path: $($entry.FullName)"
        }
    }
    $installedFiles = @($allEntries | Where-Object { -not $_.PSIsContainer })
    $expectedBySuffix = @{}
    foreach ($f in $Files) {
        $suffix = $f.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
        $expectedBySuffix[$suffix] = $f
    }
    $toDelete = [System.Collections.Generic.List[string]]::new()
    $toReplace = [System.Collections.Generic.List[object]]::new()
    $toAdd = [System.Collections.Generic.List[object]]::new()
    foreach ($inst in $installedFiles) {
        $suffix = $inst.FullName.Substring($Folder.FullName.Length + 1).Replace('\', '/')
        if (-not $expectedBySuffix.ContainsKey($suffix)) {
            $toDelete.Add("$Relative/$suffix")
            continue
        }
        $fileRel = "$Relative/$suffix"
        if (-not (Test-SameSkillFile $inst.FullName $expectedBySuffix[$suffix] $catalog[$compId].Files[$fileRel])) {
            $toReplace.Add([pscustomobject]@{ Destination = $inst.FullName; Relative = $fileRel; Source = $expectedBySuffix[$suffix].FullName })
        }
    }
    $checkedDirectories = @{}
    foreach ($suffix in $expectedBySuffix.Keys) {
        $fileRel = "$Relative/$suffix"
        $dest = Get-EfesProjectFilePath $root $fileRel $checkedDirectories
        if (-not [IO.File]::Exists($dest)) {
            $toAdd.Add([pscustomobject]@{ Destination = $dest; Relative = $fileRel; Source = $expectedBySuffix[$suffix].FullName })
        }
    }
    if ($toDelete.Count -eq 0 -and $toReplace.Count -eq 0 -and $toAdd.Count -eq 0) {
        $preserved.Add($Relative)
        return
    }
    $Writing.Value = $true
    foreach ($old in $toDelete) { Add-Operation $old $null -Delete }
    if ($toDelete.Count) {
        foreach ($dir in $allEntries) {
            if ($dir.PSIsContainer) { $prune.Add($dir.FullName.Substring($root.TrimEnd('\','/').Length + 1).Replace('\','/')) }
        }
    }
    foreach ($u in (@($toAdd.ToArray()) + @($toReplace.ToArray()))) { Add-Operation $u.Relative ([IO.File]::ReadAllBytes($u.Source)) }
    $updated.Add($Relative)
}

function Add-ProjectSkill($Skill, [string] $Relative) {
    $compId = "skill:$($Skill.Name)"
    if ($Resolution.ContainsKey($compId)) { $ResolveConflicts = $Resolution[$compId] }
    if ($excludedSet.Contains($compId)) { return }
    # A retired companion may still appear in Git until the upgrade is committed.
    $missingTracked = @($deleted -like "$Relative/*" | Where-Object { $catalog[$compId].Files.Contains($_) })
    if ($deleted -contains $Relative -or $missingTracked.Count) {
        Add-EfesConflict $Relative $compId 'tracked_deletion' "Tracked skill path '$Relative' has deletions in Git." `
            'Restore or commit the tracked deletion before retrying.' @('Manual')
        return
    }
    $writing = $false
    try {
        $destination = Resolve-ProjectPath $Relative
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $true
        $files = $catalog[$compId].SourceFiles
        if ($item) {
            if (Update-EfesSkill $Skill $item $Relative $files ([ref]$writing)) { return }
            if ($ResolveConflicts -eq 'Overwrite') {
                Overwrite-EfesSkill $Skill $item $Relative $files ([ref]$writing)
                return
            }
            $checkedDirectories = @{}
            foreach ($file in $files) {
                $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
                $installedPath = Get-EfesProjectFilePath $root "$Relative/$suffix" $checkedDirectories
                if (-not [IO.File]::Exists($installedPath) -or
                    -not (Test-SameSkillFile $installedPath $file $catalog[$compId].Files["$Relative/$suffix"])) {
                    $pItem = $planById[$compId]
                    $sKind = if ($pItem -and $pItem.State -eq 'locally_modified') { 'locally_modified_skill' } else { 'unknown_skill' }
                    Add-EfesConflict $Relative $compId $sKind `
                        'Installed skill differs from the target release.' `
                        "Run with -ResolveConflicts Overwrite to replace with backup, or exclude '$compId' via -ExcludeComponents." `
                        @('Overwrite', 'ExcludeComponents', 'Preserve')
                    return
                }
            }
            $preserved.Add($Relative)
            return
        }
        $writing = $true
        $writing = $true
        foreach ($file in $files) {
            $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
            Add-Operation "$Relative/$suffix" ([IO.File]::ReadAllBytes($file.FullName))
        }
        $added.Add($Relative)
    } catch {
        if ($writing) { throw }
        Write-Verbose $_.Exception.Message
        Add-EfesConflict $Relative $compId 'incompatible_path' $_.Exception.Message `
            'Replace the symlink or incompatible path with a regular directory/file.' @('Manual')
    }
}


$txRolledBack = $false
try {
    if ($Uninstall -or $PruneExcluded) {
        foreach ($id in $catalog.Keys) {
            if (!$Uninstall -and (!$excludedSet.Contains($id) -or $id -notlike 'skill:*')) { continue }
            foreach ($rel in $catalog[$id].Files.Keys) {
                $full = Get-EfesProjectFilePath $root $rel
                if (![IO.File]::Exists($full)) { continue }
                $hash = $existingManifest.components.$id.files.$rel
                if ($rel -in $existingManifest.createdFiles -and $hash -and (Get-EfesFileLfHash $full) -ceq $hash) {
                    Add-Operation $rel $null -Delete
                } elseif ($rel -eq 'AGENTS.md' -and $existingManifest.blockHash) {
                    $body = $utf8.GetString([IO.File]::ReadAllBytes($full))
                    $block = Get-EfesMarkerBlockState $body
                    if ($block.State -eq 'valid' -and (Get-EfesLfHash $block.Inner) -ceq $existingManifest.blockHash) {
                        $rest = $body -creplace '(?ms)^<!-- EFES:START -->[ \t]*\r?\n.*?\r?\n<!-- EFES:END -->[ \t]*\r?(\n|\z)', ''
                        Update-ProjectText $full $body $rest $rel
                    } else { $preserved.Add($rel) }
                } else { $preserved.Add($rel) }
            }
        }
    }
    if ($Uninstall) {
        Add-Operation 'docs/efes/manifest.json' $null -Delete
    } else {
    if ([string]::IsNullOrWhiteSpace($Goal)) { $Goal = 'Confirm the project goal with the user.' }
    Add-ProjectFile 'docs/memory/context.md' "# Context`n`n$Goal`n"
    Add-ProjectFile 'docs/memory/progress.md' "# Progress`n`nSetup started.`n`nNext action: Choose the first useful step toward the goal.`n"
    Add-ProjectFile 'docs/memory/decisions.md' "# Decisions`n`nRecord decisions here when they affect future work.`n"
    $founderEnabled = if ($DisableFounder) { 'false' } else { 'null' }
    $projectProfileJson = "{`n  `"schemaVersion`": 1,`n  `"intent`": `"$ProjectIntent`",`n  `"founder`": {`n    `"enabled`": $founderEnabled,`n    `"domain`": null`n  }`n}`n"
    if (-not $codexProfile) {
        if ($deleted -contains 'docs' -or $deleted -contains 'docs/memory' -or $deleted -contains $profilePath) {
            $profileConflict = $true
            Add-EfesConflict $profilePath "file:$profilePath" 'tracked_deletion' "Tracked path '$profilePath' is deleted in Git." `
                'Restore or commit the tracked deletion before retrying.' @('Manual')
        } else {
            try {
                $projCheck = Get-EfesProjectFilePath $root $profilePath
                if ([IO.File]::Exists($projCheck)) {
                    $null = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($projCheck))
                }
            } catch {
                $profileConflict = $true
                $pKind = if ($_.Exception.Message -match 'Incompatible path|Invalid project path') { 'incompatible_path' } else { 'invalid_json' }
                $pAction = if ($pKind -eq 'invalid_json') { 'Repair or remove invalid JSON in docs/memory/project.json and re-run.' }
                           else { 'Replace the symlink or incompatible path with a regular file.' }
                Add-EfesConflict $profilePath "file:$profilePath" $pKind $_.Exception.Message $pAction @('Manual')
            }
        }
    }
    if (-not $profileConflict) { Add-ProjectFile $profilePath $projectProfileJson }
    Merge-ProjectGitIgnore
    Add-ProjectFile 'docs/efes/ponytail-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $contentSource 'skills/licenses/ponytail.txt')))
    Add-ProjectFile 'docs/efes/superpowers-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $contentSource 'skills/superpowers/LICENSE')))

    foreach ($skill in $skills) {
        foreach ($layout in @('.agents/skills', '.claude/skills')) {
            Add-ProjectSkill $skill "$layout/$($skill.Name)"
        }
    }

    $queryReady = @('.agents/skills/efes-code-map') |
        Where-Object { $added.Contains($_) -or $updated.Contains($_) -or $preserved.Contains($_) }
    if (!$codexProfile -and $Profile -ne 'Full' -and 'skill:smart-routing' -notin $effectiveExclusions -and
        !($added.Contains('.agents/skills/smart-routing') -or $updated.Contains('.agents/skills/smart-routing') -or $preserved.Contains('.agents/skills/smart-routing'))) {
        $installedAgents = $installedAgents -replace '(?m)^At the start of a fresh session.*\r?\n',''
        $agentsWithoutQuery = $agentsWithoutQuery -replace '(?m)^At the start of a fresh session.*\r?\n',''
        $catalog['instructions:AGENTS.md'].Files['AGENTS.md'] = Get-EfesLfHash $installedAgents
    }
    foreach ($name in @('AGENTS.md', 'CLAUDE.md', 'GEMINI.md')) {
        Set-ProjectInstructions $name
    }

    # Maintain docs/efes/manifest.json only when missing or state changed (preserves repeat-run no-op).
    if (-not $codexProfile) {
        $projParsed = $null
        if (-not $profileConflict) {
            try {
                $projFile = Get-EfesProjectFilePath $root $profilePath
                if ([IO.File]::Exists($projFile)) {
                    $projParsed = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($projFile))
                }
            } catch {
                $profileConflict = $true
                Add-EfesConflict $profilePath "file:$profilePath" 'invalid_json' $_.Exception.Message `
                    'Repair or remove invalid JSON in docs/memory/project.json and re-run.' @('Manual')
                Write-Verbose $_.Exception.Message
            }
        }
        $effectiveIntent = if ($projParsed -and $projParsed.intent) { [string]$projParsed.intent } else { $ProjectIntent }
        $effectiveFounder = $null
        if ($projParsed -and $projParsed.founder) { $effectiveFounder = $projParsed.founder.enabled }
        elseif ($DisableFounder) { $effectiveFounder = $false }
    }

    $prevExclusions = if ($existingManifest -and $existingManifest.profile -and $existingManifest.profile.excludedComponents) {
        (@($existingManifest.profile.excludedComponents) | Sort-Object -Unique) -join ','
    } else { '' }
    $currExclusions = $requestedExclusions -join ','
    $receiptProfile = [ordered]@{
        projectIntent = $effectiveIntent
        founderEnabled = $effectiveFounder
        excludedComponents = $requestedExclusions
    }
    $wiringChanged = $false
    if (!$codexProfile) {
        $receiptProfile.installProfile = $Profile
        $receiptProfile.includedComponents = $explicitSkills
        $receiptProfile.policyExcludedComponents = $policyExclusions
        $wiringChanged = $existingManifest.profile.installProfile -ne $Profile -or
            ($existingManifest.profile.includedComponents -join ',') -ne ($explicitSkills -join ',') -or
            ($existingManifest.profile.policyExcludedComponents -join ',') -ne ($policyExclusions -join ',')
    }
    if ($codexProfile) {
        $receiptProfile.wiring = 'codex-v1'
        $receiptProfile.efesmapEnabled = $efesmapEnabled
        $receiptProfile.policyExcludedComponents = $policyExclusions
        $wiringChanged = $existingManifest.profile.wiring -cne $receiptProfile.wiring -or
            $existingManifest.profile.efesmapEnabled -cne $efesmapEnabled -or
            ($existingManifest.profile.policyExcludedComponents -join ',') -cne ($policyExclusions -join ',')
    }
    $manifestNeedsWrite = ($operations.Count -gt 0) -or ($null -eq $existingManifest) -or ($added.Count -gt 0) -or ($updated.Count -gt 0) -or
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
            Add-EfesConflict 'docs/efes/manifest.json' 'file:docs/efes/manifest.json' 'incompatible_path' $_.Exception.Message `
                'Replace the symlink or incompatible path at docs/efes/manifest.json with a regular file.' @('Manual')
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
                if ($operations.Contains($p)) {
                    $op = $operations[$p]
                    if ($op.Change.After -ceq $upFiles[$p]) { continue }
                    try { if ((Get-EfesLfHash ($utf8.GetString($op.Data))) -ceq $upFiles[$p]) { continue } } catch {}
                    $allMatch = $false
                    break
                }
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
        if (!$codexProfile) {
            $created = @($existingManifest.createdFiles | Where-Object { $_ -and (!$operations.Contains($_) -or $operations[$_].Change.Action -ne 'delete') })
            $created += @($operations.Values | Where-Object { $_.Change.Action -eq 'create' } | ForEach-Object { $_.Change.Path })
            $manifestObj.createdFiles = @($created | Sort-Object -Unique)
            $manifestObj.blockHash = $existingManifest.blockHash
            if ($operations.Contains('AGENTS.md')) {
                $block = Get-EfesMarkerBlockState ($utf8.GetString($operations['AGENTS.md'].Data))
                $manifestObj.blockHash = if ($block.State -eq 'valid') { Get-EfesLfHash $block.Inner }
            }
        }
        Add-Operation 'docs/efes/manifest.json' ($utf8.GetBytes(($manifestObj | ConvertTo-Json -Depth 8) + "`n"))
        }
    }

    }
    $filePlan = @($operations.Values | ForEach-Object Change | Sort-Object Path)
    foreach ($item in $plan.Items) {
        if ($Uninstall -or $item.State -eq 'excluded') {
            if ($item.Paths | Where-Object { $operations.Contains($_) }) { $item.Action = 'remove' }
            elseif ($Uninstall) { $item.Action = 'preserve' }
            continue
        }
        $choice = if ($Resolution.ContainsKey($item.Id)) { $Resolution[$item.Id] } else { $ResolveConflicts }
        $changed = @($item.Paths | Where-Object { $operations.Contains($_) })
        if ($changed.Count -and $item.State -in @('unknown','locally_modified')) {
            $item.Action = if ($choice -eq 'Overwrite') { 'overwrite' } elseif ($choice -eq 'Merge') { 'merge' } else { 'update' }
            $item.Reason += ' See FilePlan for exact changes.'
        } elseif (!$changed.Count -and $item.Id -like 'instructions:*' -and $preserved.Contains($item.Id.Substring(13))) {
            $item.Action = 'noop'
            $item.Reason = 'Existing rules already satisfy this instruction.'
        }
        if ($item.State -eq 'obsolete') { Add-EfesConflict $item.Id $item.Id 'obsolete' $item.Reason 'Review obsolete component.' @('Manual') }
    }
    $identity = [ordered]@{ root=$root; uninstall=[bool]$Uninstall; source=$sourceResult.Commit; files=$filePlan; prune=@($prune | Sort-Object); conflicts=$conflicts.ToArray() }
    $planHash = Get-EfesLfHash ($identity | ConvertTo-Json -Depth 6 -Compress)
    if ($ExpectedPlan -and $ExpectedPlan -ne $planHash) { throw 'Plan changed since preview. Review the new plan.' }
    if ($effectiveMode -ne 'Apply') {
        return [pscustomobject]@{
            Status='planned'; Mode=$effectiveMode; Source=$sourceResult; UpdatePlan=$plan
            Profile=$Profile; PlanHash=$planHash; FilePlan=$filePlan; PruneIfEmpty=$prune.ToArray(); Readiness='UNVERIFIED'
            Transaction=[pscustomobject]@{ Recovered=$recovery.Recovered; RolledBack=$false }
            Added=@(); Updated=@(); Preserved=$preserved.ToArray()
            Conflicts=$conflicts.ToArray(); ConflictDetails=$conflictDetails.ToArray(); Map=$null
        }
    }
    $tx = Start-EfesTransaction $root -CheckWriteAccess:$Bootstrap
    $tx.ExpectedAfter = [ordered]@{}
    foreach ($change in $filePlan) { $tx.ExpectedAfter[$change.Path] = $change.After }
    if ($filePlan.Count) { Invoke-Operations }
    foreach ($change in $filePlan) {
        $full = Get-EfesProjectFilePath $root $change.Path
        if ((Get-EfesRecoveryHash $full) -cne [string]$change.After) { throw "Verification failed for $($change.Path)" }
    }
    if (!$Uninstall) { Test-EfesPostApplySmoke $root $writtenPaths.ToArray() }
    $recoveryDir = Save-EfesRecovery $tx $root
    Complete-EfesTransaction $tx
} catch {
    $txRolledBack = $true
    if ($tx) { Restore-EfesTransaction $tx $root }
    throw
}

$state = if ($excludedSet.Contains('skill:efes-code-map')) { 'excluded' } else { 'pending' }
$map = [pscustomobject]@{ Status = $state; NextAction = 'Use the local efesmap daily refresh when enabled.' }
[pscustomobject]@{
    Status = 'ok'
    Profile = $Profile
    PlanHash = $planHash
    FilePlan = $filePlan
    PruneIfEmpty = $prune.ToArray()
    Readiness = if ($conflicts.Count) { 'DEGRADED' } else { 'UNVERIFIED' }
    Mode = $effectiveMode
    Source = $sourceResult
    UpdatePlan = $plan
    Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $txRolledBack; Backup = $recoveryDir }
    Added = $added.ToArray()
    Updated = $updated.ToArray()
    Preserved = $preserved.ToArray()
    Conflicts = $conflicts.ToArray()
    ConflictDetails = $conflictDetails.ToArray()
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
