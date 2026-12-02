function Get-EfesLfHash([string] $Text) {
    $utf8 = [Text.UTF8Encoding]::new($false)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $lf = $Text -replace '\r\n', "`n"
        [BitConverter]::ToString($algorithm.ComputeHash($utf8.GetBytes($lf))).Replace('-', '')
    } finally { $algorithm.Dispose() }
}

function Get-EfesFileLfHash([string] $FullPath) {
    $ext = [IO.Path]::GetExtension($FullPath)
    if ($ext -in @('.md', '.ps1', '.json', '.txt', '.yaml', '.yml', '.gitignore', '.graphifyignore', '')) {
        $utf8 = [Text.UTF8Encoding]::new($false, $true)
        try {
            $text = $utf8.GetString([IO.File]::ReadAllBytes($FullPath))
            return Get-EfesLfHash $text
        } catch { }
    }
    $algorithm = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($FullPath)
    try {
        [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '')
    } finally {
        $stream.Dispose()
        $algorithm.Dispose()
    }
}

function Read-EfesReleaseMetadata([string] $SourceRoot) {
    $path = Join-Path $SourceRoot 'efes-release.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    try {
        $data = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($path))
        if ($data -is [pscustomobject] -and $data.schemaVersion -eq 1 -and $data.version -and $data.repository) {
            return $data
        }
    } catch { return $null }
    return $null
}

function Parse-EfesSemVer([string] $Tag) {
    if ($Tag -cmatch '^v(\d+)\.(\d+)\.(\d+)$') {
        return [pscustomobject]@{
            Major = [int] $Matches[1]
            Minor = [int] $Matches[2]
            Patch = [int] $Matches[3]
            Tag = $Tag
        }
    }
    return $null
}

function Resolve-EfesUpstream(
    [string] $LocalSource,
    [string] $Channel,
    [string] $Ref,
    [string] $UpstreamUrl,
    [switch] $CheckUpstream,
    [string] $CacheRoot = (Join-Path ([IO.Path]::GetTempPath()) 'efes-upstream-cache')
) {
    $localRelease = Read-EfesReleaseMetadata $LocalSource
    $canonicalRepo = if ($localRelease) { [string] $localRelease.repository } else { 'https://github.com/Lnchol/efes.git' }
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1

    if (-not $CheckUpstream -and -not $Channel -and -not $Ref -and -not $UpstreamUrl) {
        $localCommit = 'local'
        if ($git) {
            $ErrorActionPreference = 'SilentlyContinue'
            $PSNativeCommandUseErrorActionPreference = $false
            $sha = (& $git.Source -C $LocalSource rev-parse HEAD 2>$null)
            if ($LASTEXITCODE -eq 0 -and $sha) { $localCommit = $sha.Trim() }
        }
        return [pscustomobject]@{
            Ok = $true
            SourceRoot = $LocalSource
            Repository = $canonicalRepo
            Channel = 'local'
            ResolvedRef = 'local'
            Commit = $localCommit
            Release = $localRelease
            FromCache = $false
            Error = $null
        }
    }

    if (-not $git) {
        return [pscustomobject]@{ Ok = $false; Error = 'Git is required to resolve an upstream EFES release.' }
    }
    $repoUrl = if ($UpstreamUrl) { $UpstreamUrl } else { $canonicalRepo }
    $effectiveChannel = if ($Ref) { 'ref' } elseif ($Channel) { $Channel } else { 'stable' }

    $ErrorActionPreference = 'SilentlyContinue'
    $PSNativeCommandUseErrorActionPreference = $false
    $lsOutput = @(& $git.Source ls-remote $repoUrl 2>$null)
    if ($LASTEXITCODE -ne 0) {
        return [pscustomobject]@{ Ok = $false; Error = "Could not reach EFES upstream '$repoUrl'." }
    }

    $refs = @{}
    foreach ($line in $lsOutput) {
        if ($line -match '^([0-9a-f]{40})\s+(.+)$') {
            $refs[$Matches[2].Trim()] = $Matches[1]
        }
    }

    $resolvedRef = $null
    $resolvedCommit = $null
    if ($Ref) {
        if ($Ref -cmatch '^[0-9a-f]{40}$') {
            $resolvedRef = $Ref
            $resolvedCommit = $Ref
        } elseif ($refs.ContainsKey("refs/tags/$Ref^{}")) {
            $resolvedRef = "refs/tags/$Ref"
            $resolvedCommit = $refs["refs/tags/$Ref^{}"]
        } elseif ($refs.ContainsKey("refs/tags/$Ref")) {
            $resolvedRef = "refs/tags/$Ref"
            $resolvedCommit = $refs["refs/tags/$Ref"]
        } elseif ($refs.ContainsKey("refs/heads/$Ref")) {
            $resolvedRef = "refs/heads/$Ref"
            $resolvedCommit = $refs["refs/heads/$Ref"]
        } elseif ($refs.ContainsKey($Ref)) {
            $resolvedRef = $Ref
            $resolvedCommit = $refs[$Ref]
        } else {
            return [pscustomobject]@{ Ok = $false; Error = "Requested EFES ref '$Ref' was not found on '$repoUrl'." }
        }
    } elseif ($effectiveChannel -eq 'stable') {
        $candidates = @()
        foreach ($r in $refs.Keys) {
            if ($r -cmatch '^refs/tags/([^\^]+)$') {
                $tag = $Matches[1]
                $sv = Parse-EfesSemVer $tag
                if ($sv) {
                    $peeled = if ($refs.ContainsKey("refs/tags/$tag^{}")) { $refs["refs/tags/$tag^{}"] } else { $refs[$r] }
                    $candidates += [pscustomobject]@{ Major = $sv.Major; Minor = $sv.Minor; Patch = $sv.Patch; Tag = $tag; Commit = $peeled }
                }
            }
        }
        $best = $candidates | Sort-Object Major, Minor, Patch -Descending | Select-Object -First 1
        if (-not $best) {
            return [pscustomobject]@{ Ok = $false; Error = "No stable release tag (vX.Y.Z) found on '$repoUrl'. Use -Channel main or -Ref to select a branch/commit explicitly." }
        }
        $resolvedRef = "refs/tags/$($best.Tag)"
        $resolvedCommit = $best.Commit
    } else {
        if (-not $refs.ContainsKey('refs/heads/main')) {
            return [pscustomobject]@{ Ok = $false; Error = "Channel 'main' (refs/heads/main) was not found on '$repoUrl'." }
        }
        $resolvedRef = 'refs/heads/main'
        $resolvedCommit = $refs['refs/heads/main']
    }

    $treesRoot = Join-Path $CacheRoot 'trees'
    $cachedTree = Join-Path $treesRoot $resolvedCommit
    $fromCache = $true
    if (-not (Test-Path -LiteralPath (Join-Path $cachedTree 'efes-release.json') -PathType Leaf)) {
        $fromCache = $false
        $null = [IO.Directory]::CreateDirectory($treesRoot)
        $stageDir = Join-Path $treesRoot ('.stage-' + [Guid]::NewGuid().ToString('N'))
        $fetchRepo = Join-Path $stageDir 'repo'
        $extractDir = Join-Path $stageDir 'tree'
        $zipPath = Join-Path $stageDir 'tree.zip'
        $null = [IO.Directory]::CreateDirectory($fetchRepo)
        $null = [IO.Directory]::CreateDirectory($extractDir)
        try {
            $null = & $git.Source -C $fetchRepo init --quiet 2>$null
            $null = & $git.Source -C $fetchRepo fetch --quiet --depth=1 $repoUrl $resolvedCommit 2>$null
            if ($LASTEXITCODE -ne 0) {
                $null = & $git.Source -C $fetchRepo fetch --quiet --depth=1 $repoUrl $resolvedRef 2>$null
                if ($LASTEXITCODE -ne 0) {
                    return [pscustomobject]@{ Ok = $false; Error = "Failed to fetch pinned EFES commit $resolvedCommit from '$repoUrl'." }
                }
            }
            $fetchedSha = (& $git.Source -C $fetchRepo rev-parse FETCH_HEAD 2>$null)
            if ($LASTEXITCODE -ne 0 -or $fetchedSha.Trim() -cne $resolvedCommit) {
                return [pscustomobject]@{ Ok = $false; Error = "Fetched commit did not match pinned commit $resolvedCommit." }
            }
            # Extract declarative release data, templates, and skills only (never execute remote scripts).
            $null = & $git.Source -C $fetchRepo -c core.autocrlf=false archive --format=zip -o $zipPath FETCH_HEAD efes-release.json templates/project skills 2>$null
            if ($LASTEXITCODE -ne 0) {
                return [pscustomobject]@{ Ok = $false; Error = "Failed to archive declarative files from pinned EFES commit $resolvedCommit." }
            }
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extractDir)
            if (-not (Test-Path -LiteralPath $cachedTree)) {
                [IO.Directory]::Move($extractDir, $cachedTree)
            }
        } finally {
            if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    $remoteRelease = Read-EfesReleaseMetadata $cachedTree
    if (-not $remoteRelease) {
        return [pscustomobject]@{ Ok = $false; Error = "Pinned EFES commit $resolvedCommit is missing valid efes-release.json metadata." }
    }
    return [pscustomobject]@{
        Ok = $true
        SourceRoot = $cachedTree
        Repository = $repoUrl
        Channel = $effectiveChannel
        ResolvedRef = $resolvedRef
        Commit = $resolvedCommit
        Release = $remoteRelease
        FromCache = $fromCache
        Error = $null
    }
}

function Read-EfesHostManifest([string] $ProjectRoot) {
    $path = Join-Path $ProjectRoot 'docs/efes/manifest.json'
    $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if (-not $item -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
    try {
        $data = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($item.FullName))
        if ($data -is [pscustomobject] -and $data.schemaVersion -ge 1) { return $data }
    } catch { return $null }
    return $null
}

function Write-EfesHostManifest([string] $ProjectRoot, $Manifest) {
    $dest = Join-Path $ProjectRoot 'docs/efes/manifest.json'
    $dir = Split-Path -Parent $dest
    if (-not (Test-Path -LiteralPath $dir)) { $null = [IO.Directory]::CreateDirectory($dir) }
    $utf8 = [Text.UTF8Encoding]::new($false)
    $json = ($Manifest | ConvertTo-Json -Depth 8) + "`n"
    $temp = Join-Path $dir ('.efes-manifest-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllText($temp, $json, $utf8)
        if (Test-Path -LiteralPath $dest -PathType Leaf) {
            [IO.File]::Replace($temp, $dest, [NullString]::Value)
        } else {
            [IO.File]::Move($temp, $dest)
        }
    } finally {
        if (Test-Path -LiteralPath $temp -PathType Leaf) { [IO.File]::Delete($temp) }
    }
}

function Get-EfesObjectMap($Obj) {
    $map = @{}
    if ($Obj -is [pscustomobject]) {
        foreach ($p in $Obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
    } elseif ($Obj -is [hashtable] -or $Obj -is [Collections.Specialized.OrderedDictionary]) {
        foreach ($k in $Obj.Keys) { $map[$k] = $Obj[$k] }
    }
    return $map
}

function Get-EfesUpstreamCatalog([string] $SourceRoot, [string[]] $SkillNames, [bool] $QueryReady) {
    $catalog = [ordered]@{}

    $agentsTemplate = [IO.File]::ReadAllText((Join-Path $SourceRoot 'templates/project/AGENTS.md'))
    $ruleLine = $agentsTemplate -split '\r?\n' | Where-Object { $_ -like 'At the start of every coding task,*' }
    $agentsEffective = if ($QueryReady) { $agentsTemplate } else { $agentsTemplate.Replace($ruleLine, '').TrimEnd() + "`n" }
    $catalog['instructions:AGENTS.md'] = [pscustomobject]@{
        Id = 'instructions:AGENTS.md'
        Ownership = 'managed'
        Files = [ordered]@{ 'AGENTS.md' = (Get-EfesLfHash $agentsEffective) }
    }
    $claudeTemplate = [IO.File]::ReadAllText((Join-Path $SourceRoot 'templates/project/CLAUDE.md'))
    $catalog['instructions:CLAUDE.md'] = [pscustomobject]@{
        Id = 'instructions:CLAUDE.md'
        Ownership = 'managed'
        Files = [ordered]@{ 'CLAUDE.md' = (Get-EfesLfHash $claudeTemplate) }
    }

    $skillRoot = Join-Path $SourceRoot 'skills'
    foreach ($name in $SkillNames) {
        $skillDir = if (Test-Path -LiteralPath (Join-Path $skillRoot $name) -PathType Container) {
            Join-Path $skillRoot $name
        } else {
            Join-Path (Join-Path $skillRoot 'superpowers') $name
        }
        if (-not (Test-Path -LiteralPath $skillDir -PathType Container)) { continue }
        $files = [ordered]@{}
        foreach ($file in (Get-ChildItem -LiteralPath $skillDir -File -Recurse -Force | Sort-Object FullName)) {
            $suffix = $file.FullName.Substring($skillDir.Length + 1).Replace('\', '/')
            $hash = Get-EfesFileLfHash $file.FullName
            $files[".agents/skills/$name/$suffix"] = $hash
            $files[".claude/skills/$name/$suffix"] = $hash
        }
        $catalog["skill:$name"] = [pscustomobject]@{
            Id = "skill:$name"
            Ownership = 'managed'
            Files = $files
        }
    }
    return $catalog
}

function Get-EfesUpdatePlan(
    [string] $ProjectRoot,
    $Upstream,
    $Catalog,
    [string[]] $ExcludeComponents,
    [switch] $AllowBreaking,
    [hashtable] $KnownLegacyHashes,
    [hashtable] $KnownLegacyCompanionHashes,
    [string[]] $KnownLegacyAgentsHashes
) {
    $hostManifest = Read-EfesHostManifest $ProjectRoot
    $release = $Upstream.Release

    # Preserve existing exclusions and merge any newly requested exclusions.
    $excludedSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    if ($hostManifest -and $hostManifest.profile -and $hostManifest.profile.excludedComponents) {
        foreach ($e in $hostManifest.profile.excludedComponents) { if ($e) { $null = $excludedSet.Add([string]$e) } }
    }
    foreach ($e in $ExcludeComponents) { if ($e) { $null = $excludedSet.Add([string]$e) } }
    $excludedList = @($excludedSet | Sort-Object)

    # Check release compatibility.
    $compatible = $true
    $blockedReason = $null
    if ($release) {
        $hostSchema = if ($hostManifest) { [int]$hostManifest.schemaVersion } else { 1 }
        if ($hostSchema -lt [int]$release.minHostManifestSchema -or $hostSchema -gt [int]$release.maxHostManifestSchema) {
            $compatible = $false
            $blockedReason = "Target EFES release $($release.version) requires host manifest schema $($release.minHostManifestSchema)..$($release.maxHostManifestSchema); installed schema is $hostSchema."
        } elseif ($release.breaking -eq $true -and -not $AllowBreaking) {
            $compatible = $false
            $blockedReason = "Target EFES release $($release.version) is marked breaking. Review migration notes and re-run with -AllowBreaking to proceed."
        }
    }

    $baseComponents = if ($hostManifest) { Get-EfesObjectMap $hostManifest.components } else { @{} }
    $items = [System.Collections.Generic.List[object]]::new()

    foreach ($id in $Catalog.Keys) {
        $comp = $Catalog[$id]
        $upFiles = Get-EfesObjectMap $comp.Files
        $paths = @($upFiles.Keys | Sort-Object)

        if ($excludedSet.Contains($id)) {
            $items.Add([pscustomobject]@{ Id = $id; State = 'excluded'; Action = 'skip'; Paths = $paths; Reason = 'Excluded by project profile.' })
            continue
        }
        if (-not $compatible) {
            $items.Add([pscustomobject]@{ Id = $id; State = 'incompatible'; Action = 'block'; Paths = $paths; Reason = $blockedReason })
            continue
        }

        $localFiles = @{}
        foreach ($p in $paths) {
            $full = Join-Path $ProjectRoot $p
            $item = Get-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
            if ($item -and -not $item.PSIsContainer -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                $localFiles[$p] = Get-EfesFileLfHash $full
            }
        }

        if ($localFiles.Count -eq 0) {
            $items.Add([pscustomobject]@{ Id = $id; State = 'missing'; Action = 'install'; Paths = $paths; Reason = 'Component is not installed.' })
            continue
        }

        $allMatchUpstream = ($localFiles.Count -eq $paths.Count)
        if ($allMatchUpstream) {
            foreach ($p in $paths) {
                if ($localFiles[$p] -cne $upFiles[$p]) { $allMatchUpstream = $false; break }
            }
        }
        if ($allMatchUpstream) {
            $items.Add([pscustomobject]@{ Id = $id; State = 'current'; Action = 'noop'; Paths = $paths; Reason = 'Matches target release.' })
            continue
        }

        if ($baseComponents.ContainsKey($id)) {
            $baseFiles = Get-EfesObjectMap $baseComponents[$id].files
            $matchesBase = $true
            foreach ($p in $localFiles.Keys) {
                if (-not $baseFiles.ContainsKey($p) -or ($localFiles[$p] -cne $baseFiles[$p] -and $localFiles[$p] -cne $upFiles[$p])) {
                    $matchesBase = $false
                    break
                }
            }
            if ($matchesBase) {
                $items.Add([pscustomobject]@{ Id = $id; State = 'outdated'; Action = 'update'; Paths = $paths; Reason = 'Local matches recorded base; safe automatic update.' })
            } else {
                $items.Add([pscustomobject]@{ Id = $id; State = 'locally_modified'; Action = 'pause'; Paths = $paths; Reason = 'Local edits diverge from base and upstream; preserve for review.' })
            }
            continue
        }

        # Conservative legacy detection without manifest.
        $isKnownLegacy = $false
        if ($id -eq 'instructions:AGENTS.md' -and $localFiles.ContainsKey('AGENTS.md')) {
            $trimmedHash = Get-EfesLfHash (([IO.File]::ReadAllText((Join-Path $ProjectRoot 'AGENTS.md'))).Trim().TrimStart([char]0xFEFF))
            if ($KnownLegacyAgentsHashes -contains $trimmedHash) { $isKnownLegacy = $true }
        } elseif ($id -like 'skill:*') {
            $skillName = $id.Substring(6)
            if ($KnownLegacyHashes.ContainsKey($skillName)) {
                $anyKnown = $false
                $allSafe = $true
                foreach ($p in $localFiles.Keys) {
                    $leaf = Split-Path -Leaf $p
                    if ($localFiles[$p] -ceq $upFiles[$p]) { continue }
                    if ($leaf -ceq 'SKILL.md' -and ($KnownLegacyHashes[$skillName] -contains $localFiles[$p])) {
                        $anyKnown = $true
                    } elseif ($KnownLegacyCompanionHashes.ContainsKey($skillName) -and $KnownLegacyCompanionHashes[$skillName].ContainsKey($leaf) -and ($KnownLegacyCompanionHashes[$skillName][$leaf] -contains $localFiles[$p])) {
                        $anyKnown = $true
                    } else {
                        $allSafe = $false
                        break
                    }
                }
                if ($anyKnown -and $allSafe) { $isKnownLegacy = $true }
            }
        }

        if ($isKnownLegacy) {
            $items.Add([pscustomobject]@{ Id = $id; State = 'outdated'; Action = 'update'; Paths = $paths; Reason = 'Recognized legacy stock component; safe automatic update.' })
        } else {
            $items.Add([pscustomobject]@{ Id = $id; State = 'unknown'; Action = 'preserve'; Paths = $paths; Reason = 'Unrecognized pre-existing file(s); ownership not assumed.' })
        }
    }

    # Detect obsolete managed components present in previous manifest but absent upstream.
    foreach ($oldId in ($baseComponents.Keys | Sort-Object)) {
        if (-not $Catalog.Contains($oldId) -and $baseComponents[$oldId].ownership -eq 'managed') {
            $oldFiles = Get-EfesObjectMap $baseComponents[$oldId].files
            $items.Add([pscustomobject]@{ Id = $oldId; State = 'obsolete'; Action = 'pause'; Paths = @($oldFiles.Keys | Sort-Object); Reason = 'Removed in target release; requires explicit approval before removal.' })
        }
    }

    $counts = [ordered]@{ missing = 0; outdated = 0; current = 0; locally_modified = 0; incompatible = 0; obsolete = 0; unknown = 0; excluded = 0 }
    foreach ($it in $items) { if ($counts.Contains($it.State)) { $counts[$it.State]++ } }

    [pscustomobject]@{
        Compatible = $compatible
        BlockedReason = $blockedReason
        InstalledVersion = if ($hostManifest -and $hostManifest.upstream) { $hostManifest.upstream.version } else { $null }
        InstalledCommit = if ($hostManifest -and $hostManifest.upstream) { $hostManifest.upstream.commit } else { $null }
        TargetVersion = if ($release) { $release.version } else { $null }
        TargetCommit = $Upstream.Commit
        ExcludedComponents = $excludedList
        Counts = [pscustomobject]$counts
        Items = $items.ToArray()
    }
}

function Start-EfesTransaction([string] $ProjectRoot) {
    $name = '.efes-update-' + [Guid]::NewGuid().ToString('N')
    $dir = Join-Path $ProjectRoot $name
    $null = [IO.Directory]::CreateDirectory($dir)
    $tx = [pscustomobject]@{
        Dir = $dir
        JournalPath = Join-Path $dir 'journal.json'
        Added = [System.Collections.Generic.List[string]]::new()
        Backups = [ordered]@{}
    }
    Save-EfesTxJournal $tx 'in_progress'
    return $tx
}

function Save-EfesTxJournal($Tx, [string] $Status) {
    $utf8 = [Text.UTF8Encoding]::new($false)
    $payload = [ordered]@{
        schemaVersion = 1
        status = $Status
        added = $Tx.Added.ToArray()
        backups = $Tx.Backups
    }
    [IO.File]::WriteAllText($Tx.JournalPath, ($payload | ConvertTo-Json -Depth 6) + "`n", $utf8)
}

function Backup-EfesTxFile($Tx, [string] $ProjectRoot, [string] $Relative) {
    if (-not $Tx) { return }
    $norm = $Relative.Replace('\', '/')
    if ($Tx.Backups.Contains($norm) -or $Tx.Added.Contains($norm)) { return }
    $full = Join-Path $ProjectRoot $norm
    if (Test-Path -LiteralPath $full -PathType Leaf) {
        $backupName = 'b-' + ([Guid]::NewGuid().ToString('N')) + '.bak'
        $backupFull = Join-Path $Tx.Dir $backupName
        [IO.File]::Copy($full, $backupFull, $true)
        $Tx.Backups[$norm] = $backupName
    } else {
        $Tx.Added.Add($norm)
    }
    Save-EfesTxJournal $Tx 'in_progress'
}

function Restore-EfesTransaction($Tx, [string] $ProjectRoot) {
    if (-not $Tx -or -not (Test-Path -LiteralPath $Tx.Dir)) { return }
    $backupMap = Get-EfesObjectMap $Tx.Backups
    foreach ($rel in $backupMap.Keys) {
        $bak = Join-Path $Tx.Dir $backupMap[$rel]
        $dest = Join-Path $ProjectRoot $rel
        if (Test-Path -LiteralPath $bak -PathType Leaf) {
            $parent = Split-Path -Parent $dest
            if (-not (Test-Path -LiteralPath $parent)) { $null = [IO.Directory]::CreateDirectory($parent) }
            [IO.File]::Copy($bak, $dest, $true)
        }
    }
    foreach ($rel in $Tx.Added) {
        $dest = Join-Path $ProjectRoot $rel
        if (Test-Path -LiteralPath $dest -PathType Leaf) {
            [IO.File]::Delete($dest)
        }
    }
    Remove-Item -LiteralPath $Tx.Dir -Recurse -Force -ErrorAction SilentlyContinue
}

function Complete-EfesTransaction($Tx) {
    if (-not $Tx -or -not (Test-Path -LiteralPath $Tx.Dir)) { return }
    Save-EfesTxJournal $Tx 'committed'
    Remove-Item -LiteralPath $Tx.Dir -Recurse -Force -ErrorAction SilentlyContinue
}

function Repair-EfesInterruptedUpdate([string] $ProjectRoot) {
    $recovered = $false
    foreach ($dir in Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter '.efes-update-*' -Force -ErrorAction SilentlyContinue) {
        if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $journalPath = Join-Path $dir.FullName 'journal.json'
        if (Test-Path -LiteralPath $journalPath -PathType Leaf) {
            try {
                $j = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($journalPath))
                if ($j.status -eq 'in_progress') {
                    $tx = [pscustomobject]@{
                        Dir = $dir.FullName
                        JournalPath = $journalPath
                        Added = @($j.added)
                        Backups = $j.backups
                    }
                    Restore-EfesTransaction $tx $ProjectRoot
                    $recovered = $true
                    continue
                }
            } catch { }
        }
        Remove-Item -LiteralPath $dir.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
    [pscustomobject]@{ Recovered = $recovered }
}

function Test-EfesPostApplySmoke([string] $ProjectRoot, [string[]] $WrittenPaths) {
    foreach ($rel in $WrittenPaths) {
        $full = Join-Path $ProjectRoot $rel
        $item = Get-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
        if (-not $item -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Smoke check failed: missing or linked path $rel."
        }
    }
    $projPath = Join-Path $ProjectRoot 'docs/memory/project.json'
    if (Test-Path -LiteralPath $projPath -PathType Leaf) {
        $proj = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($projPath))
        if ($proj.schemaVersion -ne 1) { throw 'Smoke check failed: invalid docs/memory/project.json schemaVersion.' }
    }
    $manPath = Join-Path $ProjectRoot 'docs/efes/manifest.json'
    if (Test-Path -LiteralPath $manPath -PathType Leaf) {
        $man = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manPath))
        if ($man.schemaVersion -ne 1) { throw 'Smoke check failed: invalid docs/efes/manifest.json schemaVersion.' }
    }
}
