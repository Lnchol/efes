function Get-EfesLocalAppData {
    $localData = [Environment]::GetFolderPath('LocalApplicationData')
    # Windows app containers redirect LocalApplicationData to a session-specific directory.
    if ($env:OS -eq 'Windows_NT' -and $localData -match '[\\/]Packages[\\/]sandbox\.\{[^}]+\}[\\/]AC$') {
        $localData = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'AppData/Local'
    }
    $localData
}

function Get-EfesLfHash([string] $Text) {
    $utf8 = [Text.UTF8Encoding]::new($false)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $lf = $Text -replace '\r\n', "`n"
        [BitConverter]::ToString($algorithm.ComputeHash($utf8.GetBytes($lf))).Replace('-', '')
    } finally { $algorithm.Dispose() }
}

function Get-EfesFileLfHash([string] $FullPath, [switch] $Exact) {
    $ext = [IO.Path]::GetExtension($FullPath)
    if (-not $Exact -and $ext -in @('.md', '.ps1', '.json', '.txt', '.yaml', '.yml', '.gitignore', '.efesmapignore', '')) {
        $utf8 = [Text.UTF8Encoding]::new($false, $true)
        try {
            $text = $utf8.GetString([IO.File]::ReadAllBytes($FullPath))
            return Get-EfesLfHash $text
        } catch [Text.DecoderFallbackException] { }
    }
    $stream = [IO.File]::OpenRead($FullPath)
    $algorithm = [Security.Cryptography.SHA256]::Create()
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

function Invoke-EfesSourceGit([string] $Git, [bool] $LocalOnly, [string[]] $Arguments) {
    $previousProtocols = $env:GIT_ALLOW_PROTOCOL
    $previousLazyFetch = $env:GIT_NO_LAZY_FETCH
    try {
        if ($LocalOnly) {
            $env:GIT_ALLOW_PROTOCOL = 'file'
            $env:GIT_NO_LAZY_FETCH = '1'
        }
        & $Git @Arguments 2>$null
    } finally {
        if ($LocalOnly) {
            $env:GIT_ALLOW_PROTOCOL = $previousProtocols
            $env:GIT_NO_LAZY_FETCH = $previousLazyFetch
        }
    }
}

function Resolve-EfesUpstream(
    [string] $LocalSource,
    [string] $Channel,
    [string] $Ref,
    [string] $UpstreamUrl,
    [switch] $CheckUpstream,
    [string] $ExpectedCommit,
    [switch] $Offline,
    [string] $CacheRoot = (Join-Path ([IO.Path]::GetTempPath()) 'efes-upstream-cache')
) {
    $canonicalRepo = 'https://github.com/Lnchol/efes.git'
    $localRelease = if (-not $ExpectedCommit) { Read-EfesReleaseMetadata $LocalSource }
    if ($localRelease) { $canonicalRepo = [string] $localRelease.repository }
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $useLocal = $Offline -or (-not $CheckUpstream -and -not $Channel -and -not $Ref -and -not $UpstreamUrl)

    if ($Offline -and -not $ExpectedCommit) {
        return [pscustomobject]@{ Ok = $false; Error = '-Offline requires an approved -ExpectedCommit.' }
    }
    if ($ExpectedCommit) {
        if ($Channel -or $CheckUpstream -or $UpstreamUrl) {
            return [pscustomobject]@{ Ok = $false; Error = 'An approved pin cannot be combined with a channel, an upstream check, or a source override.' }
        }
        $ExpectedCommit = $ExpectedCommit.ToLowerInvariant()
        if (-not $Ref) { $Ref = $ExpectedCommit }
        if ($Ref -match '\A[0-9a-f]{40}\z') { $Ref = $Ref.ToLowerInvariant() }
        elseif ($Ref -cmatch '\A(?:refs/tags/)?(v[0-9]+\.[0-9]+\.[0-9]+)\z') { $Ref = $Matches[1] }
        else {
            return [pscustomobject]@{ Ok = $false; Error = 'An approved pin requires a release tag or a full commit ref.' }
        }
    }

    if ($useLocal -and -not $ExpectedCommit) {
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
        return [pscustomobject]@{ Ok = $false; Error = 'Git is required to resolve the EFES release.' }
    }
    $repoUrl = if ($UpstreamUrl) { $UpstreamUrl } else { $canonicalRepo }
    $effectiveChannel = if ($useLocal) { 'local' } elseif ($Ref) { 'ref' } elseif ($Channel) { $Channel } else { 'stable' }
    $fetchSource = if ($useLocal) { $LocalSource } else { $repoUrl }

    $ErrorActionPreference = 'SilentlyContinue'
    $PSNativeCommandUseErrorActionPreference = $false
    if ($useLocal) {
        $lsOutput = @(Invoke-EfesSourceGit $git.Source $true @('--no-replace-objects', '-C', $LocalSource, 'show-ref', '--dereference'))
    } else {
        $lsOutput = @(& $git.Source ls-remote $repoUrl 2>$null)
        if ($LASTEXITCODE -ne 0) {
            return [pscustomobject]@{ Ok = $false; Error = "Could not reach EFES upstream '$repoUrl'." }
        }
    }

    $refs = if ($ExpectedCommit) { [hashtable]::new([StringComparer]::Ordinal) } else { @{} }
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
            return [pscustomobject]@{ Ok = $false; Error = "Requested EFES ref '$Ref' was not found in '$fetchSource'." }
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

    if ($ExpectedCommit -and $resolvedCommit -cne $ExpectedCommit) {
        return [pscustomobject]@{ Ok = $false; Error = "Resolved EFES ref '$resolvedRef' does not match the approved commit $ExpectedCommit." }
    }

    $treesRoot = Join-Path $CacheRoot 'trees'
    $cachedTree = Join-Path $treesRoot $resolvedCommit
    if ($ExpectedCommit -and (Test-Path -LiteralPath $cachedTree)) {
        return [pscustomobject]@{ Ok = $false; Error = 'Approved EFES resolution requires a fresh source tree.' }
    }
    $fromCache = $true
    if ($ExpectedCommit -or -not (Test-Path -LiteralPath (Join-Path $cachedTree 'efes-release.json') -PathType Leaf)) {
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
            if ($LASTEXITCODE -ne 0) {
                return [pscustomobject]@{ Ok = $false; Error = 'Could not initialize the temporary EFES source repository.' }
            }
            $fetchArguments = @('-C', $fetchRepo, 'fetch', '--quiet', '--depth=1', '--no-recurse-submodules', $fetchSource)
            $null = Invoke-EfesSourceGit $git.Source $useLocal ($fetchArguments + $resolvedCommit)
            if ($LASTEXITCODE -ne 0) {
                $null = Invoke-EfesSourceGit $git.Source $useLocal ($fetchArguments + $resolvedRef)
                if ($LASTEXITCODE -ne 0) {
                    return [pscustomobject]@{ Ok = $false; Error = "Failed to fetch pinned EFES commit $resolvedCommit from '$fetchSource'." }
                }
            }
            $fetchedSha = (& $git.Source --no-replace-objects -C $fetchRepo rev-parse 'FETCH_HEAD^{commit}' 2>$null)
            if ($LASTEXITCODE -ne 0 -or $fetchedSha.Trim() -cne $resolvedCommit) {
                return [pscustomobject]@{ Ok = $false; Error = "Fetched commit did not match pinned commit $resolvedCommit." }
            }
            # Extract declarative release data, templates, and skills only (never execute remote scripts).
            $null = & $git.Source --no-replace-objects -C $fetchRepo -c core.autocrlf=false archive --format=zip -o $zipPath $resolvedCommit efes-release.json templates/project skills 2>$null
            if ($LASTEXITCODE -ne 0) {
                return [pscustomobject]@{ Ok = $false; Error = "Failed to archive declarative files from pinned EFES commit $resolvedCommit." }
            }
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extractDir)
            if ($ExpectedCommit -or -not (Test-Path -LiteralPath $cachedTree)) {
                try {
                    [IO.Directory]::Move($extractDir, $cachedTree)
                } catch [IO.IOException] {
                    if ($ExpectedCommit -or -not (Test-Path -LiteralPath (Join-Path $cachedTree 'efes-release.json') -PathType Leaf)) { throw }
                    $fromCache = $true
                }
            }
        } finally {
            if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    $remoteRelease = Read-EfesReleaseMetadata $cachedTree
    if (-not $remoteRelease) {
        return [pscustomobject]@{ Ok = $false; Error = "Pinned EFES commit $resolvedCommit is missing valid efes-release.json metadata." }
    }
    if ($ExpectedCommit -and ($remoteRelease.repository -cne $canonicalRepo -or
        ($resolvedRef -clike 'refs/tags/v*' -and $resolvedRef -cne "refs/tags/v$($remoteRelease.version)"))) {
        return [pscustomobject]@{ Ok = $false; Error = 'Pinned EFES release metadata does not match the approved repository or release tag.' }
    }
    if ($ExpectedCommit -and ($remoteRelease.version -isnot [string] -or $remoteRelease.breaking -isnot [bool] -or
        $remoteRelease.minHostManifestSchema -notmatch '\A[1-9][0-9]*\z' -or
        $remoteRelease.maxHostManifestSchema -notmatch '\A[1-9][0-9]*\z')) {
        return [pscustomobject]@{ Ok = $false; Error = 'Pinned EFES release metadata is missing version or compatibility evidence.' }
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
        PinVerified = [bool] $ExpectedCommit
        Error = $null
    }
}

function Get-EfesProjectFilePath([string] $ProjectRoot, [string] $Relative, $CheckedDirectories, [switch] $Directory) {
    $parts = $Relative.Split('/')
    $path = $ProjectRoot
    $parentExists = $true
    for ($i = 0; $i -lt $parts.Length; $i++) {
        $part = $parts[$i]
        if (-not $part -or $part -match '[\\:*?"<>|\x00-\x1f]|[. ]$') { throw "Invalid project path: $Relative" }
        $path = [IO.Path]::Combine($path, $part)
        if (-not $parentExists) { continue }
        $expectDirectory = $Directory -or $i -lt $parts.Length - 1
        if ($expectDirectory -and $null -ne $CheckedDirectories -and $CheckedDirectories.ContainsKey($path)) {
            $parentExists = $CheckedDirectories[$path]
            continue
        }
        try {
            $attributes = [IO.File]::GetAttributes($path)
            if (($attributes -band [IO.FileAttributes]::ReparsePoint) -or
                [bool]($attributes -band [IO.FileAttributes]::Directory) -ne $expectDirectory) {
                throw "Incompatible path: $path"
            }
        } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
            $parentExists = $false
        }
        if ($expectDirectory -and $null -ne $CheckedDirectories) {
            $CheckedDirectories[$path] = $parentExists
        }
    }
    $path
}

function Read-EfesHostManifest([string] $ProjectRoot) {
    try { $path = Get-EfesProjectFilePath $ProjectRoot 'docs/efes/manifest.json' } catch { return $null }
    if (-not [IO.File]::Exists($path)) { return $null }
    try {
        $data = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($path))
        if ($data -is [pscustomobject] -and $data.schemaVersion -ge 1) { return $data }
    } catch { Write-Verbose $_.Exception.Message }
    throw "Invalid Efes manifest at '$path'. Restore or repair it before running setup."
}

function Write-EfesJsonFile([string] $Destination, $Data) {
    $dir = Split-Path -Parent $Destination
    $utf8 = [Text.UTF8Encoding]::new($false)
    $json = ($Data | ConvertTo-Json -Depth 8) + "`n"
    $temp = Join-Path $dir ('.efes-json-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllText($temp, $json, $utf8)
        if ([IO.File]::Exists($Destination)) {
            [IO.File]::Replace($temp, $Destination, [NullString]::Value)
        } else {
            [IO.File]::Move($temp, $Destination)
        }
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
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

function Get-EfesUpstreamCatalog([string] $SourceRoot, $Skills, [string] $AgentsTemplate) {
    $catalog = [ordered]@{}

    $catalog['instructions:AGENTS.md'] = [pscustomobject]@{
        Id = 'instructions:AGENTS.md'
        Ownership = 'managed'
        Files = [ordered]@{ 'AGENTS.md' = (Get-EfesLfHash $AgentsTemplate) }
    }
    $claudeTemplate = [IO.File]::ReadAllText((Join-Path $SourceRoot 'templates/project/CLAUDE.md'))
    $catalog['instructions:CLAUDE.md'] = [pscustomobject]@{
        Id = 'instructions:CLAUDE.md'
        Ownership = 'managed'
        Files = [ordered]@{ 'CLAUDE.md' = (Get-EfesLfHash $claudeTemplate) }
    }

    foreach ($skill in $Skills) {
        $name = $skill.Name
        $sourceFiles = @(Get-ChildItem -LiteralPath $skill.FullName -File -Recurse -Force | Sort-Object FullName)
        $files = [ordered]@{}
        foreach ($file in $sourceFiles) {
            $suffix = $file.FullName.Substring($skill.FullName.Length + 1).Replace('\', '/')
            $hash = Get-EfesFileLfHash $file.FullName
            $files[".agents/skills/$name/$suffix"] = $hash
            $files[".claude/skills/$name/$suffix"] = $hash
        }
        $catalog["skill:$name"] = [pscustomobject]@{
            Id = "skill:$name"
            Ownership = 'managed'
            Files = $files
            SourceFiles = $sourceFiles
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
    [string[]] $KnownLegacyAgentsHashes,
    $HostManifest
) {
    $release = $Upstream.Release

    # Apply resolves persisted choices and profile policy before constructing its target rules.
    $excludedSet = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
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
    $identities = [System.Collections.Generic.List[object]]::new()
    $checkedDirectories = @{}

    foreach ($id in $Catalog.Keys) {
        $comp = $Catalog[$id]
        $upFiles = Get-EfesObjectMap $comp.Files
        $paths = @($upFiles.Keys | Sort-Object)

        if ($excludedSet.Contains($id)) {
            $present = @(foreach ($p in $paths) {
                try { $full = Get-EfesProjectFilePath $ProjectRoot $p $checkedDirectories } catch { continue }
                if ([IO.File]::Exists($full)) { $p }
            })
            $items.Add([pscustomobject]@{ Id = $id; State = 'excluded'; Action = 'skip'; Paths = $paths; PresentPaths = $present; Reason = 'Excluded by project profile.' })
            continue
        }
        if (-not $compatible) {
            $items.Add([pscustomobject]@{ Id = $id; State = 'incompatible'; Action = 'block'; Paths = $paths; Reason = $blockedReason })
            continue
        }

        $localFiles = @{}
        $pathConflict = $null
        foreach ($p in $paths) {
            try { $full = Get-EfesProjectFilePath $ProjectRoot $p $checkedDirectories } catch { $pathConflict = $_.Exception.Message; continue }
            if ([IO.File]::Exists($full)) { $localFiles[$p] = Get-EfesFileLfHash $full }
        }
        $hasMismatch = $false
        foreach ($p in $localFiles.Keys) {
            if ($localFiles[$p] -cne $upFiles[$p]) { $hasMismatch = $true; break }
        }
        if ($Upstream.PinVerified) {
            $identities.Add([pscustomobject]@{
                Id = $id
                Kind = 'sha256-files'
                Expected = $comp.Files
                Observed = $localFiles
                Evidence = 'disk'
                Status = if ($hasMismatch) { 'mismatch' }
                         elseif ($localFiles.Count -ne $paths.Count) { 'missing_evidence' }
                         else { 'match' }
            })
        }
        if ($localFiles.Count -eq 0) {
            if ($pathConflict) {
                $items.Add([pscustomobject]@{ Id = $id; State = 'unknown'; Action = 'preserve'; Paths = $paths; Reason = $pathConflict })
            } else {
                $items.Add([pscustomobject]@{ Id = $id; State = 'missing'; Action = 'install'; Paths = $paths; Reason = 'Component is not installed.' })
            }
            continue
        }

        # Removed companions have no target hash. Only retire reviewed stock copies.
        if ($id -in 'skill:smart-routing','skill:efes-code-map' -and $KnownLegacyCompanionHashes) {
            $name=$id.Substring(6)
            $legacy=$KnownLegacyCompanionHashes[$name]
            foreach ($oldName in 'office-routes.json','ant.mjs') {
                if (-not $legacy -or -not $legacy.ContainsKey($oldName)) { continue }
                foreach ($layout in '.agents','.claude') {
                    $rel="$layout/skills/$name/$oldName"
                    if ($upFiles.ContainsKey($rel)) { continue }
                    try { $full=Get-EfesProjectFilePath $ProjectRoot $rel } catch { continue }
                    if (-not [IO.File]::Exists($full)) { continue }
                    if ($legacy[$oldName] -contains (Get-EfesFileLfHash $full)) { $hasMismatch=$true }
                    else { $pathConflict="Preserve customized $rel" }
                }
            }
            if ($pathConflict) {
                $items.Add([pscustomobject]@{Id=$id;State='locally_modified';Action='pause';Paths=$paths;Reason=$pathConflict})
                continue
            }
        }
        $allMatchUpstream = ($localFiles.Count -eq $paths.Count -and -not $hasMismatch)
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
                    $prefix = ".agents/skills/$skillName/"
                    $altPrefix = ".claude/skills/$skillName/"
                    $suffix = if ($p.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { $p.Substring($prefix.Length) }
                              elseif ($p.StartsWith($altPrefix, [StringComparison]::OrdinalIgnoreCase)) { $p.Substring($altPrefix.Length) }
                              else { $leaf }
                    if ($localFiles[$p] -ceq $upFiles[$p]) { continue }
                    if ($leaf -ceq 'SKILL.md' -and ($KnownLegacyHashes[$skillName] -contains $localFiles[$p])) {
                        $anyKnown = $true
                    } elseif ($KnownLegacyCompanionHashes.ContainsKey($skillName)) {
                        $skillLegacy = $KnownLegacyCompanionHashes[$skillName]
                        $companionHashes = if ($skillLegacy.ContainsKey($suffix)) { $skillLegacy[$suffix] } elseif ($skillLegacy.ContainsKey($leaf)) { $skillLegacy[$leaf] } else { $null }
                        if ($companionHashes -and ($companionHashes -contains $localFiles[$p])) {
                            $anyKnown = $true
                        } else {
                            $allSafe = $false
                            break
                        }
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
        ComponentIdentities = $identities.ToArray()
    }
}

function Assert-EfesBootstrapWriteAccess([string] $ProjectRoot) {
    $probePath = Join-Path $ProjectRoot ('.efes-bootstrap-probe-' + [Guid]::NewGuid().ToString('N'))
    try {
        $probe = [IO.FileStream]::new($probePath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write,
            [IO.FileShare]::None, 1, [IO.FileOptions]::DeleteOnClose)
        $probe.Dispose()
    } catch {
        throw "Codex needs project write access to '$ProjectRoot'. Open that repository in an authorized writable workspace and retry. $($_.Exception.Message)"
    }
}

function Start-EfesTransaction([string] $ProjectRoot, [switch] $CheckWriteAccess) {
    $name = '.efes-update-' + [Guid]::NewGuid().ToString('N')
    $dir = Join-Path $ProjectRoot $name
    [pscustomobject]@{
        Dir = $dir
        JournalPath = Join-Path $dir 'journal.json'
        Added = [System.Collections.Generic.List[string]]::new()
        Backups = [ordered]@{}
        ExpectedAfter = $null
        CreatedDirectories = [System.Collections.Generic.List[string]]::new()
        CheckWriteAccess = $CheckWriteAccess
    }
}

function Save-EfesTxJournal($Tx, [string] $Status) {
    $payload = [ordered]@{
        schemaVersion = 1
        status = $Status
        added = @($Tx.Added.ToArray())
        backups = $Tx.Backups
        expectedAfter = $Tx.ExpectedAfter
        createdDirectories = @($Tx.CreatedDirectories.ToArray())
    }
    Write-EfesJsonFile $Tx.JournalPath $payload
}

function Backup-EfesTxFile($Tx, [string] $ProjectRoot, [string[]] $Relative) {
    $changed = $false
    foreach ($norm in $Relative) {
        if ($Tx.Backups.Contains($norm) -or $Tx.Added.Contains($norm)) { continue }
        if (-not [IO.Directory]::Exists($Tx.Dir)) {
            if ($Tx.CheckWriteAccess) { Assert-EfesBootstrapWriteAccess $ProjectRoot }
            $null = [IO.Directory]::CreateDirectory($Tx.Dir)
            Save-EfesTxJournal $Tx 'in_progress'
        }
        $full = [IO.Path]::Combine($ProjectRoot, $norm)
        if ([IO.File]::Exists($full)) {
            $backupName = 'b-' + ([Guid]::NewGuid().ToString('N')) + '.bak'
            [IO.File]::Copy($full, (Join-Path $Tx.Dir $backupName))
            $Tx.Backups[$norm] = $backupName
        } else {
            $Tx.Added.Add($norm)
            for ($parent = [IO.Path]::GetDirectoryName($norm); $parent; $parent = [IO.Path]::GetDirectoryName($parent)) {
                $relativeParent = $parent.Replace('\', '/')
                if ($Tx.CreatedDirectories.Contains($relativeParent) -or
                    [IO.Directory]::Exists([IO.Path]::Combine($ProjectRoot, $relativeParent))) { break }
                $Tx.CreatedDirectories.Add($relativeParent)
            }
        }
        $changed = $true
    }
    if ($changed) { Save-EfesTxJournal $Tx 'in_progress' }
}

function Restore-EfesTransaction($Tx, [string] $ProjectRoot) {
    if (-not $Tx -or -not (Test-Path -LiteralPath $Tx.Dir)) { return }
    $backupMap = Get-EfesObjectMap $Tx.Backups
    $destinations = @{}
    foreach ($rel in (@($backupMap.Keys) + @($Tx.Added))) {
        $destinations[$rel] = Get-EfesProjectFilePath $ProjectRoot $rel
    }
    $directories = foreach ($rel in $Tx.CreatedDirectories) {
        Get-EfesProjectFilePath $ProjectRoot $rel -Directory
    }
    foreach ($name in $backupMap.Values) {
        if ($name -cnotmatch '^b-[a-f0-9]{32}\.bak$' -or -not [IO.File]::Exists((Get-EfesProjectFilePath $Tx.Dir $name))) {
            throw "Update recovery backup is missing or invalid in '$($Tx.Dir)'."
        }
    }
    if ($null -ne $Tx.ExpectedAfter) {
        $expected = Get-EfesObjectMap $Tx.ExpectedAfter
        foreach ($rel in $destinations.Keys) {
            $current = Get-EfesRecoveryHash $destinations[$rel]
            $original = if ($backupMap.ContainsKey($rel)) { Get-EfesRecoveryHash (Join-Path $Tx.Dir $backupMap[$rel]) } else { '' }
            if (!$expected.ContainsKey($rel) -or ($current -cne $original -and $current -cne $expected[$rel])) {
                throw "Recovery paused for a newer edit at $rel. Backups retained in $($Tx.Dir)."
            }
        }
    }
    foreach ($rel in $backupMap.Keys) {
        $dest = $destinations[$rel]
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        [IO.File]::Copy((Join-Path $Tx.Dir $backupMap[$rel]), $dest, $true)
    }
    foreach ($rel in $Tx.Added) {
        $dest = $destinations[$rel]
        if ([IO.File]::Exists($dest)) { [IO.File]::Delete($dest) }
    }
    foreach ($directory in ($directories | Sort-Object Length -Descending)) {
        if ([IO.Directory]::Exists($directory) -and
            -not ([IO.Directory]::EnumerateFileSystemEntries($directory) | Select-Object -First 1)) {
            [IO.Directory]::Delete($directory)
        }
    }
    Complete-EfesTransaction $Tx
}

function Complete-EfesTransaction($Tx) {
    if (-not $Tx -or -not (Test-Path -LiteralPath $Tx.Dir)) { return }
    Save-EfesTxJournal $Tx 'committed'
    Remove-Item -LiteralPath $Tx.Dir -Recurse -Force -ErrorAction SilentlyContinue
}

function Repair-EfesInterruptedUpdate([string] $ProjectRoot, [switch] $InspectOnly, [switch] $CheckWriteAccess) {
    $recovered = $false
    foreach ($dir in Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter '.efes-update-*' -Force -ErrorAction SilentlyContinue) {
        if ($dir.Name -cnotmatch '^\.efes-update-[a-f0-9]{32}$' -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        $journalPath = Join-Path $dir.FullName 'journal.json'
        try {
            $journalPath = Get-EfesProjectFilePath $dir.FullName 'journal.json'
            $j = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($journalPath))
            if ($j.schemaVersion -ne 1 -or $j.status -cnotin @('in_progress', 'committed') -or
                $j.added -isnot [array] -or $j.backups -isnot [pscustomobject]) { throw 'Invalid journal format.' }
            $directoryEntries = $j.PSObject.Properties['createdDirectories']
            $createdDirectories = [System.Collections.Generic.List[string]]::new()
            if ($directoryEntries) {
                if ($directoryEntries.Value -isnot [array] -or
                    @($directoryEntries.Value | Where-Object { $_ -isnot [string] }).Count) { throw 'Invalid journal directory entries.' }
                $createdDirectories.AddRange([string[]]$directoryEntries.Value)
            }
        } catch {
            throw "Cannot read update journal '$journalPath'. The recovery files were preserved. $($_.Exception.Message)"
        }
        if ($InspectOnly) {
            if ($j.status -eq 'committed') { continue }
            throw "An interrupted update needs recovery in '$ProjectRoot'. Run setup with -Mode Apply to recover it."
        }
        if ($CheckWriteAccess) { Assert-EfesBootstrapWriteAccess $ProjectRoot }
        if ($j.status -eq 'committed') {
            Remove-Item -LiteralPath $dir.FullName -Recurse -Force -ErrorAction SilentlyContinue
            continue
        }
        $tx = [pscustomobject]@{
            Dir = $dir.FullName
            JournalPath = $journalPath
            Added = [System.Collections.Generic.List[string]]::new([string[]]$j.added)
            Backups = $j.backups
            ExpectedAfter = $j.expectedAfter
            CreatedDirectories = $createdDirectories
        }
        Restore-EfesTransaction $tx $ProjectRoot
        $recovered = $true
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
    if ($WrittenPaths -contains 'docs/memory/project.json') {
        $proj = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($projPath))
        if ($proj.schemaVersion -ne 1) { throw 'Smoke check failed: invalid docs/memory/project.json schemaVersion.' }
    }
    $manPath = Join-Path $ProjectRoot 'docs/efes/manifest.json'
    if ($WrittenPaths -contains 'docs/efes/manifest.json') {
        $man = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manPath))
        if ($man.schemaVersion -ne 1) { throw 'Smoke check failed: invalid docs/efes/manifest.json schemaVersion.' }
    }
}

function Get-EfesRecoveryHash([string] $File) {
    if (-not [IO.File]::Exists($File)) { return '' }
    $stream = [IO.File]::OpenRead($File)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '')
    } finally {
        $stream.Dispose()
        $algorithm.Dispose()
    }
}

function Save-EfesRecovery($Tx,[string]$ProjectRoot) {
    if (-not $Tx.Backups.Count) { return }
    $dir=Join-Path (Get-EfesLocalAppData) ('EFES/recovery/'+[guid]::NewGuid().ToString('N'))
    $null=[IO.Directory]::CreateDirectory($dir)
    $items=foreach ($rel in @($Tx.Backups.Keys)+@($Tx.Added.ToArray())) {
        $file=$Tx.Backups[$rel]
        $before=''
        if ($file) {
            $from=Join-Path $Tx.Dir $file
            $to=Join-Path $dir $file
            $before=Get-EfesRecoveryHash $from
            [IO.File]::Copy($from,$to)
            if (-not $before -or $before -cne (Get-EfesRecoveryHash $to)) { throw 'Failed to verify recovery copy.' }
        }
        [ordered]@{path=$rel;file=$file;before=$before;after=(Get-EfesRecoveryHash (Get-EfesProjectFilePath $ProjectRoot $rel))}
    }
    [string[]]$createdDirs = @()
    if ($null -ne $Tx.CreatedDirectories) { [string[]]$createdDirs = $Tx.CreatedDirectories.ToArray() }
    [object[]]$itemArray = @($items)
    Write-EfesJsonFile (Join-Path $dir 'recovery.json') ([ordered]@{schema=1;root=$ProjectRoot;createdDirectories=$createdDirs;items=$itemArray})
    $dir
}
