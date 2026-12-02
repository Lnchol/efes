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
    [string[]] $ExcludeComponents = @(),
    [switch] $AllowBreaking
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$source = Split-Path -Parent $PSScriptRoot
. (Join-Path $source 'skills/efes-code-map/GraphifyCli.ps1')
. (Join-Path $source 'scripts/EfesUpdate.ps1')
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$project = Get-Item -LiteralPath $Path -Force
if (-not $project.PSIsContainer -or ($project.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Choose a real project folder.'
}
$root = $project.FullName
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
$recovery = Repair-EfesInterruptedUpdate $root

$upstream = Resolve-EfesUpstream -LocalSource $source -Channel $Channel -Ref $Ref -UpstreamUrl $UpstreamUrl -CheckUpstream:$CheckUpstream
if (-not $upstream.Ok) {
    return [pscustomobject]@{
        Status = 'error'
        Error = $upstream.Error
        Mode = $effectiveMode
        Source = $upstream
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

$knownLegacyAgentsHashes = @(
    '818ABD60F51A796A361A0580FD9071E9FCBA3287B202121E096679206722D384',
    'A7D67FA2F31BE5BA9DAD97E141482F2C6B95B8C230DA9C90D65DA0F2FDDF8E7F',
    '770B6FED4249A154BA80B095AA2CFEBB1DFA400010C6128A649E0B8DE8AFD873',
    'CF7DA553834AA9FC2CC03E4DF3BC465EDA9AE9CC455F8B0453D3CF964D6A482A',
    '1716B772F3F9B90A8F9381B231C68A990A315A550110F2CAF908B36666E90F83',
    'D9D15EA377E83E1775194EF937F9D6B9E46529619340862A96D1EF1DED2E412A',
    '37CBDB73420534AB966EC13A381CF29A8BE63F4A4603F5D2339F1590AE2E7262'
)
$knownLegacySkillHashes = @{
    'efes-code-map' = @(
        '10794073FCAA9D100AA63198A3D70718C22F69F52C05595C361831B28CE8D828',
        '13B036BA710FF893A1E485FE22465F788C9165C36639CA0ED7FE0971D7E79066',
        '939ACA9F82832409502CCFFAA3AFE2B0F64941368F93D2365C88734CF67A549B',
        'EF918BD29B58BC6379CB96A129577E145A53F4CF6005C9F6B5ED36CF737A977E',
        '4FC5273DB2AA0B443238586C3224934BCED2F956CB22A9CE51E63B1F636A6087'
    )
    'smart-routing' = @(
        'B99BEBF764BDF8A102ECA7E1ACB0ABC1DF6D94102E5438A53C76BF952A1FB8B0',
        '32C4127EB099A5825E5AA5D6C44300B7AA758E1620E94106FF0CF8FD2983FC79',
        '31BD2B3B5FFFB1A2289B734CD7A259938C2BAF5179744D2BD62CA5DFEB4A1112',
        '03A9C54A9B0A122B06CD0176246C1B157787EBFD7093CF5BE745E7592BA5C403',
        '9FFB31BF64B443D1E7B7287763CA2E6DCAF7C1DD66385FDB0AAE596463A8B8AE',
        'FA9D097EEEE2B37D874419CBA4AF787F3BD528E4834C7D0C9F217B8E5EFAE702'
    )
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
            'B4806E38FE8890437D46E7664848D4CF395FFE013580948352D7B8CB0226256D'
        )
        'Query-CodeMap.ps1' = @(
            'F30C1640AEFCA9BC93EEEE97A5411800D54DE53F234A9019A495DF2216222CD9',
            '3FE46310BEB3770EE62693B873BBE909DCB344B7BB8EB9B609860EC70EC494C2',
            '711041C7C2B4D4E927526A51874BC81742E98F23A65533D6A3EFB09C69606736'
        )
        'Update-CodeMap.ps1' = @(
            '250CB951CF27D0980F3A69977B2BA918EE40A1B01C8E89869F2DDE9ED9DFBCD8',
            '1838BBF77DD4C4A7C035507BBBF1C44F9C250DBDEBDD7326D5B8BB98FC08F6CB'
        )
        'Manage-GeminiSecret.ps1' = @(
            'A13EBB51A70D0C422683B1F447E697D430BA8D9FBA82F2B73F4390A9FD18DDCE'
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
$superpowerSkillNames = if (Test-Path -LiteralPath $superpowersRoot -PathType Container) {
    @(Get-ChildItem -LiteralPath $superpowersRoot -Directory | ForEach-Object Name)
} else { @() }
$allSkillNames = @($coreSkillNames) + @($superpowerSkillNames)

$catalog = Get-EfesUpstreamCatalog -SourceRoot $contentSource -SkillNames $allSkillNames -QueryReady $true
$plan = Get-EfesUpdatePlan -ProjectRoot $root -Upstream $upstream -Catalog $catalog `
    -ExcludeComponents $ExcludeComponents -AllowBreaking:$AllowBreaking `
    -KnownLegacyHashes $knownLegacySkillHashes -KnownLegacyCompanionHashes $knownLegacyCompanionHashes `
    -KnownLegacyAgentsHashes $knownLegacyAgentsHashes

$planById = @{}
foreach ($item in $plan.Items) { $planById[$item.Id] = $item }
$excludedSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($e in $plan.ExcludedComponents) { $null = $excludedSet.Add($e) }

if ($effectiveMode -in @('Check', 'Plan')) {
    return [pscustomobject]@{
        Status = if ($plan.Compatible) { 'planned' } else { 'incompatible' }
        Error = $plan.BlockedReason
        Mode = $effectiveMode
        Source = [pscustomobject]@{ Repository = $upstream.Repository; Channel = $upstream.Channel; ResolvedRef = $upstream.ResolvedRef; Version = $plan.TargetVersion; Commit = $upstream.Commit; FromCache = $upstream.FromCache }
        UpdatePlan = $plan
        Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $false }
        Added = @()
        Updated = @()
        Preserved = @($plan.Items | Where-Object { $_.State -in @('current', 'locally_modified', 'unknown', 'obsolete', 'excluded') } | ForEach-Object Id)
        Conflicts = @($plan.Items | Where-Object { $_.State -in @('locally_modified', 'unknown', 'obsolete', 'incompatible') } | ForEach-Object Id)
        Graphify = $null
        Map = $null
    }
}

if (-not $plan.Compatible) {
    return [pscustomobject]@{
        Status = 'incompatible'
        Error = $plan.BlockedReason
        Mode = $effectiveMode
        Source = [pscustomobject]@{ Repository = $upstream.Repository; Channel = $upstream.Channel; ResolvedRef = $upstream.ResolvedRef; Version = $plan.TargetVersion; Commit = $upstream.Commit; FromCache = $upstream.FromCache }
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

function Resolve-ProjectPath([string] $Relative, [switch] $CreateParents) {
    $parent = $root
    $parts = $Relative.Split('/')
    for ($index = 0; $index -lt ($parts.Length - 1); $index++) {
        $parent = Join-Path $parent $parts[$index]
        $item = Get-Item -LiteralPath $parent -Force -ErrorAction SilentlyContinue
        Assert-RegularItem $item $true
        if (-not $item) {
            if (-not $CreateParents) { return }
            if ($deleted -contains ($parts[0..$index] -join '/')) { throw "Tracked parent was removed: $parent" }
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
        Backup-EfesTxFile $tx $root $Relative
        $stream = [IO.File]::Open($destination, [IO.FileMode]::CreateNew)
        try {
            $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
            $stream.Write($bytes, 0, $bytes.Length)
        } finally { $stream.Dispose() }
        $added.Add($Relative)
        $writtenPaths.Add($Relative)
    } catch { Write-Verbose $_.Exception.Message; $conflicts.Add($Relative) }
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

function Get-NormalizedTextHash([string] $Text) {
    Get-EfesLfHash $Text
}

function Set-ProjectInstructions([string] $Name) {
    $compId = "instructions:$Name"
    if ($excludedSet.Contains($compId)) { return }
    $template = [IO.File]::ReadAllText((Join-Path $contentSource "templates/project/$Name"))
    $item = Get-ProjectItem $Name
    if ($Name -eq 'AGENTS.md') {
        $rule = $template -split '\r?\n' | Where-Object { $_ -like 'At the start of every coding task,*' }
        $withoutQuery = $template.Replace($rule, '').TrimEnd() + [Environment]::NewLine
        if (-not $queryReady -and -not $item) { Add-ProjectFile $Name $withoutQuery; return }
    } else {
        $shared = Get-ProjectItem 'AGENTS.md'
        if (-not $shared -or $shared.PSIsContainer -or ($shared.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            $conflicts.Add($Name)
            return
        }
    }
    if (-not $item) { Add-ProjectFile $Name $template; return }
    if ($deleted -contains $Name) { $conflicts.Add($Name); return }
    try {
        Assert-RegularItem $item $false
        $before = $utf8.GetString([IO.File]::ReadAllBytes($item.FullName))
        $trimmed = $before.Trim().TrimStart([char] 0xFEFF)
        $planItem = $planById[$compId]
        if ($Name -eq 'AGENTS.md') {
            $digest = Get-NormalizedTextHash $trimmed
            if (($knownLegacyAgentsHashes -contains $digest) -or ($planItem -and $planItem.State -eq 'outdated')) {
                $next = if ($queryReady) { $template } else { $withoutQuery }
                if ((Get-NormalizedTextHash $before) -ceq (Get-NormalizedTextHash $next)) { $preserved.Add($Name); return }
                Update-ProjectText $item.FullName $before $next $Name
                $updated.Add($Name)
                return
            }
            if (-not $queryReady -or ($before -split '\r?\n') -ccontains $rule) { $preserved.Add($Name); return }
            $known = $trimmed -ceq $withoutQuery.Trim()
            if (-not $known -and ($AdoptRules -notcontains $Name -or $before -match '(?i)\bGraphify\b|efes-code-map')) {
                $conflicts.Add($Name)
                return
            }
        } else {
            $rule = '@AGENTS.md'
            if ($trimmed -cmatch '(?m)^@(?:\./)?AGENTS\.md[ \t]*\r?$') { $preserved.Add($Name); return }
            if ($planItem -and $planItem.State -eq 'outdated') {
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
        Update-ProjectText $item.FullName $before $after $Name
        $updated.Add($Name)
    } catch { Write-Verbose $_.Exception.Message; $conflicts.Add($Name) }
}

function Test-SameSkillFile($Installed, $Original) {
    if ((Get-FileHash -LiteralPath $Installed.FullName).Hash -eq (Get-FileHash -LiteralPath $Original.FullName).Hash) { return $true }
    if ($Original.Extension -ne '.md') { return $false }
    $installedHash = Get-NormalizedTextHash ($utf8.GetString([IO.File]::ReadAllBytes($Installed.FullName)))
    $originalHash = Get-NormalizedTextHash ($utf8.GetString([IO.File]::ReadAllBytes($Original.FullName)))
    $installedHash -eq $originalHash
}

function Update-EfesSkill($Skill, [string] $Relative, $Files) {
    $compId = "skill:$($Skill.Name)"
    $planItem = $planById[$compId]
    $manifestOutdated = ($planItem -and $planItem.State -eq 'outdated')

    if (-not $manifestOutdated -and -not $knownLegacySkillHashes.ContainsKey($Skill.Name)) { return $false }
    $folder = Get-ProjectItem $Relative
    $installed = @(Get-ChildItem -LiteralPath $folder.FullName -File -Recurse -Force)
    $entry = $installed | Where-Object { $_.FullName -ceq (Join-Path $folder.FullName 'SKILL.md') } | Select-Object -First 1
    if (-not $entry) { return $false }
    Assert-RegularItem $entry $false
    $before = $utf8.GetString([IO.File]::ReadAllBytes($entry.FullName))
    $digest = Get-NormalizedTextHash $before

    if (-not $manifestOutdated -and ($knownLegacySkillHashes[$Skill.Name] -notcontains $digest)) { return $false }

    $fileUpdates = @()
    foreach ($item in $installed) {
        Assert-RegularItem $item $false
        $suffix = $item.FullName.Substring($folder.FullName.Length + 1).Replace('\', '/')
        $expected = $Files | Where-Object { $_.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/') -ceq $suffix } | Select-Object -First 1
        if (-not $expected) { return $false }
        if (Test-SameSkillFile $item $expected) { continue }
        $itemBefore = $utf8.GetString([IO.File]::ReadAllBytes($item.FullName))
        if (-not $manifestOutdated -and $suffix -cne 'SKILL.md') {
            $knownCompanions = if ($knownLegacyCompanionHashes.ContainsKey($Skill.Name)) { $knownLegacyCompanionHashes[$Skill.Name][$item.Name] } else { $null }
            if (-not $knownCompanions -or ($knownCompanions -notcontains (Get-NormalizedTextHash $itemBefore))) { return $false }
        }
        $fileUpdates += [pscustomobject]@{ Destination = $item.FullName; Relative = "$Relative/$suffix"; Before = $itemBefore; Source = $expected.FullName }
    }
    $addedAny = $false
    foreach ($file in $Files) {
        $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
        $target = Join-Path $folder.FullName $suffix
        if (Test-Path -LiteralPath $target -PathType Leaf) { continue }
        $targetParent = Split-Path -Parent $target
        if (-not (Test-Path -LiteralPath $targetParent)) { $null = [IO.Directory]::CreateDirectory($targetParent) }
        Backup-EfesTxFile $tx $root "$Relative/$suffix"
        [IO.File]::Copy($file.FullName, $target, $false)
        $writtenPaths.Add("$Relative/$suffix")
        $addedAny = $true
    }
    if (-not $addedAny -and $fileUpdates.Count -eq 0) { return $false }
    foreach ($u in $fileUpdates) {
        Update-ProjectText $u.Destination $u.Before ([IO.File]::ReadAllText($u.Source)) $u.Relative
    }
    $updated.Add($Relative)
    return $true
}

function Add-ProjectSkill($Skill, [string] $Relative) {
    $compId = "skill:$($Skill.Name)"
    if ($excludedSet.Contains($compId)) { return }
    if ($deleted -contains $Relative -or $deleted -like "$Relative/*") { $conflicts.Add($Relative); return }
    try {
        $destination = Resolve-ProjectPath $Relative -CreateParents
        $item = Get-ProjectItem $Relative
        Assert-RegularItem $item $true
        $files = Get-ChildItem -LiteralPath $Skill.FullName -File -Recurse -Force
        if ($item) {
            if (Update-EfesSkill $Skill $Relative $files) { return }
            foreach ($file in $files) {
                $suffix = $file.FullName.Substring($Skill.FullName.Length + 1).Replace('\', '/')
                $installedPath = Resolve-ProjectPath "$Relative/$suffix"
                $installed = if ($installedPath) { Get-Item -LiteralPath $installedPath -Force -ErrorAction SilentlyContinue }
                Assert-RegularItem $installed $false
                if (-not $installed -or
                    -not (Test-SameSkillFile $installed $file)) {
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
                Backup-EfesTxFile $tx $root ("$Relative/" + $suffix.Replace('\', '/'))
                $writtenPaths.Add(("$Relative/" + $suffix.Replace('\', '/')))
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
        $pinnedGraphify = 'graphifyy==0.9.125'
        $arguments = if ([IO.Path]::GetFileNameWithoutExtension($manager.Name) -eq 'uv') { @('tool', 'install', $pinnedGraphify) } else { @('install', $pinnedGraphify) }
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

$tx = Start-EfesTransaction $root
$txRolledBack = $false
try {
    if ([string]::IsNullOrWhiteSpace($Goal)) { $Goal = 'Confirm the project goal with the user.' }
    Add-ProjectFile 'docs/memory/context.md' "# Context`n`n$Goal`n"
    Add-ProjectFile 'docs/memory/progress.md' "# Progress`n`nSetup started.`n`nNext action: Choose the first useful step toward the goal.`n"
    Add-ProjectFile 'docs/memory/decisions.md' "# Decisions`n`nRecord decisions here when they affect future work.`n"
    $founderEnabled = if ($DisableFounder) { 'false' } else { 'null' }
    $projectProfileJson = "{`n  `"schemaVersion`": 1,`n  `"intent`": `"$ProjectIntent`",`n  `"founder`": {`n    `"enabled`": $founderEnabled,`n    `"domain`": null`n  },`n  `"graphify`": {`n    `"semanticConsent`": false,`n    `"freeTierAcknowledged`": false,`n    `"provider`": `"gemini`",`n    `"model`": null,`n    `"keySource`": `"env-first`",`n    `"allowlist`": []`n  }`n}`n"
    Add-ProjectFile 'docs/memory/project.json' $projectProfileJson
    Add-ProjectFile '.gitignore' "/graphify-out/`n/docs/memory/checkpoints/`n/.efes-update-*/`n"
    Add-ProjectFile '.graphifyignore' (((Get-EfesDefaultIgnoreLines) -join "`n") + "`n")
    Add-ProjectFile 'docs/efes/ponytail-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $contentSource 'skills/licenses/ponytail.txt')))
    Add-ProjectFile 'docs/efes/superpowers-LICENSE.txt' ([IO.File]::ReadAllText((Join-Path $contentSource 'skills/superpowers/LICENSE')))

    $skills = @()
    foreach ($name in $coreSkillNames) {
        $p = Join-Path $skillRoot $name
        if (Test-Path -LiteralPath $p -PathType Container) { $skills += (Get-Item -LiteralPath $p) }
    }
    if (Test-Path -LiteralPath $superpowersRoot -PathType Container) {
        $skills += @(Get-ChildItem -LiteralPath $superpowersRoot -Directory)
    }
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
    $existingManifest = Read-EfesHostManifest $root
    $projFile = Join-Path $root 'docs/memory/project.json'
    $projParsed = if (Test-Path -LiteralPath $projFile -PathType Leaf) { ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($projFile)) } else { $null }
    $effectiveIntent = if ($projParsed -and $projParsed.intent) { [string]$projParsed.intent } else { $ProjectIntent }
    $effectiveFounder = if ($projParsed -and $projParsed.founder) { $projParsed.founder.enabled } else { if ($DisableFounder) { $false } else { $null } }

    $prevExclusions = if ($existingManifest -and $existingManifest.profile -and $existingManifest.profile.excludedComponents) {
        (@($existingManifest.profile.excludedComponents) | Sort-Object) -join ','
    } else { '' }
    $currExclusions = ($plan.ExcludedComponents | Sort-Object) -join ','
    $manifestNeedsWrite = ($null -eq $existingManifest) -or ($added.Count -gt 0) -or ($updated.Count -gt 0) -or
        ($prevExclusions -cne $currExclusions) -or
        ($existingManifest.upstream.commit -cne $upstream.Commit) -or
        ($existingManifest.upstream.version -cne $plan.TargetVersion)

    if ($manifestNeedsWrite -and ($deleted -notcontains 'docs') -and ($deleted -notcontains 'docs/efes') -and ($deleted -notcontains 'docs/efes/manifest.json')) {
        $manifestTarget = $null
        try { $manifestTarget = Resolve-ProjectPath 'docs/efes/manifest.json' -CreateParents } catch { $manifestTarget = $null }
        if ($manifestTarget) {
        $prevComps = if ($existingManifest) { Get-EfesObjectMap $existingManifest.components } else { @{} }
        $newComps = [ordered]@{}
        $postCatalog = Get-EfesUpstreamCatalog -SourceRoot $contentSource -SkillNames $allSkillNames -QueryReady ([bool]$queryReady)
        foreach ($id in $postCatalog.Keys) {
            if ($excludedSet.Contains($id)) { continue }
            $comp = $postCatalog[$id]
            $upFiles = Get-EfesObjectMap $comp.Files
            $allMatch = $true
            foreach ($p in $upFiles.Keys) {
                $full = Join-Path $root $p
                $it = Get-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
                if (-not $it -or $it.PSIsContainer -or ($it.Attributes -band [IO.FileAttributes]::ReparsePoint) -or ((Get-EfesFileLfHash $full) -cne $upFiles[$p])) {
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
            profile = [ordered]@{
                projectIntent = $effectiveIntent
                founderEnabled = $effectiveFounder
                excludedComponents = @($plan.ExcludedComponents)
            }
            components = $newComps
        }
        Backup-EfesTxFile $tx $root 'docs/efes/manifest.json'
        Write-EfesHostManifest $root $manifestObj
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

$cli = Initialize-Graphify
[pscustomobject]@{
    Status = 'ok'
    Mode = $effectiveMode
    Source = [pscustomobject]@{ Repository = $upstream.Repository; Channel = $upstream.Channel; ResolvedRef = $upstream.ResolvedRef; Version = $plan.TargetVersion; Commit = $upstream.Commit; FromCache = $upstream.FromCache }
    UpdatePlan = $plan
    Transaction = [pscustomobject]@{ Recovered = $recovery.Recovered; RolledBack = $txRolledBack }
    Added = $added.ToArray()
    Updated = $updated.ToArray()
    Graphify = $cli
    Preserved = $preserved.ToArray()
    Conflicts = $conflicts.ToArray()
    Map = Initialize-CodeMap $cli
}
