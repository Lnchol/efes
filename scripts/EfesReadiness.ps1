. (Join-Path $PSScriptRoot 'EfesUpdate.ps1')
. (Join-Path $PSScriptRoot 'EfesCodexProbe.ps1')

function New-EfesCapability([string] $Id, [string] $Requirement, [string] $Expected, [string] $Observed,
    [string] $Probe, [string] $Status, [string] $NextAction) {
    [pscustomobject]@{
        Id = $Id; Requirement = $Requirement; Expected = $Expected; Observed = $Observed
        Probe = $Probe; Status = $Status; NextAction = $NextAction
    }
}

function New-EfesReadyReport($Rows, [string] $EvidenceSource) {
    $required = @($Rows | Where-Object Requirement -eq 'required')
    if (-not $required.Count -or ($required | Where-Object Status -notin @('PASS', 'RESTART REQUIRED'))) {
        $status = 'NOT READY'; $exitCode = 1
    } elseif ($required | Where-Object Status -eq 'RESTART REQUIRED') {
        $status = 'RESTART REQUIRED'; $exitCode = 2
    } else { $status = 'READY'; $exitCode = 0 }
    [pscustomobject]@{ SchemaVersion = 1; Status = $status; ExitCode = $exitCode; EvidenceSource = $EvidenceSource; Capabilities = $Rows.ToArray() }
}

function Get-EfesIdentityDigest($Files) {
    if (-not $Files -or -not $Files.Count) { return 'missing' }
    $lines = foreach ($key in ($Files.Keys | Sort-Object)) { "$key=$($Files[$key])" }
    'sha256:' + (Get-EfesLfHash ($lines -join "`n"))
}

function Get-EfesHandoffCapability([string] $Root, $Profile) {
    $hashes = @{}
    try {
        $utf8 = [Text.UTF8Encoding]::new($false, $true)
        foreach ($name in @('context.md', 'progress.md', 'decisions.md', 'project.json')) {
            $relative = "docs/memory/$name"
            $path = Get-EfesProjectFilePath $Root $relative
            $file = Get-Item -LiteralPath $path -ErrorAction Stop
            if ($file.Length -gt 262144) { throw 'Handoff exceeds the probe budget.' }
            $text = [IO.File]::ReadAllText($path, $utf8)
            if ([string]::IsNullOrWhiteSpace($text)) { throw 'Handoff entry is empty.' }
            if ($name -eq 'project.json') {
                $project = ConvertFrom-Json -InputObject $text
                if ($project.schemaVersion -ne 1 -or $project.intent -ne $Profile.projectIntent) { throw 'Project profile differs.' }
            }
            $hashes[$relative] = Get-EfesLfHash $text
        }
        New-EfesCapability 'handoff:project-memory' 'required' 'readable handoff and matching schema-1 profile' `
            (Get-EfesIdentityDigest $hashes) 'Read and parsed project handoff' 'PASS'
    } catch {
        New-EfesCapability 'handoff:project-memory' 'required' 'readable handoff and matching schema-1 profile' `
            (Get-EfesIdentityDigest $hashes) 'Handoff read/parse did not pass' 'BLOCKED' `
            'Restore readable context, progress, decisions and project.json, then rerun the pinned installer to reconcile the profile.'
    }
}

function Get-EfesGraphifyCapability([string] $Root) {
    $id = 'runtime:graphify'
    $expected = 'versioned Graphify and a usable local map query'
    $cli = Get-Command graphify.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cli) {
        return New-EfesCapability $id 'required' $expected 'missing' 'Graphify executable lookup' 'BLOCKED' `
            'Make the reviewed Graphify executable available on PATH or opt out of Graphify, then verify again.'
    }
    $version = 'unknown'
    try {
        $versionProbe = Invoke-EfesProbeProcess $cli.Source @('--version') $Root
        if ($versionProbe.ExitCode -ne 0 -or $versionProbe.Text -notmatch '\b([0-9]+\.[0-9]+\.[0-9]+(?:[-+][0-9A-Za-z.-]+)?)\b') { throw 'Version unavailable.' }
        $version = $Matches[1]
        $graphPath = Get-EfesProjectFilePath $Root 'graphify-out/graph.json'
        $graphFile = Get-Item -LiteralPath $graphPath -ErrorAction SilentlyContinue
        if (-not $graphFile -or $graphFile.Length -gt 8388608) {
            return New-EfesCapability $id 'required' $expected $version 'Version reported; local graph absent or over the 8 MiB probe budget' 'BLOCKED' `
                'Build or refresh a scoped project map with efes-code-map, then verify again, or opt out of Graphify.'
        }
        $graph = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($graphPath))
        # A file basename can match both its file node and a declaration with the same name.
        $entry = $graph.nodes | Where-Object { $_.source_file -and $_.source_file -notmatch '\.md$' -and
            $_.id -cmatch '\A[A-Za-z0-9_][A-Za-z0-9._:/@~-]{0,255}\z' } |
            Sort-Object { $_.id.Length } -Descending | Select-Object -First 1
        if (-not $entry) { throw 'No source node to query.' }
        $wrapper = Get-EfesProjectFilePath $Root '.agents/skills/efes-code-map/Query-CodeMap.ps1'
        $shell = (Get-Process -Id $PID -ErrorAction Stop).Path
        $query = Invoke-EfesProbeProcess $shell @('-NoProfile', '-File', $wrapper, '-Path', $Root,
            '-Query', $entry.id, '-Budget', '80', '-ReadOnly') $Root
        if ($query.ExitCode -ne 0 -or $query.Text -notmatch '(?m)^.+:\d+ .+$') { throw 'No usable query hit.' }
        New-EfesCapability $id 'required' $expected $version 'Read-only map query returned a source hit' 'PASS'
    } catch {
        New-EfesCapability $id 'required' $expected $version 'Version or read-only map query failed' 'FAILED' `
            'Check the Graphify version, refresh the project map, and verify that a known source can be queried.'
    }
}

function Get-EfesReadinessReport([string] $Path, [string] $ExpectedCommit, [string] $Installer) {
    $rows = [Collections.Generic.List[object]]::new()
    $expectedPin = $ExpectedCommit.ToLowerInvariant()
    $rootItem = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (-not $rootItem -or -not $rootItem.PSIsContainer -or $rootItem.PSProvider.Name -ne 'FileSystem' -or
        ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $expectedPin -cnotmatch '\A[0-9a-f]{40}\z') {
        $rows.Add((New-EfesCapability 'release:efes' 'required' 'approved commit and project folder' 'invalid input' 'Preflight' 'BLOCKED' 'Supply the real project root and its approved full commit SHA.'))
        return New-EfesReadyReport $rows 'not-run'
    }
    $root = $rootItem.FullName
    $manifestPath = $null
    try {
        $manifestPath = Get-EfesProjectFilePath $root 'docs/efes/manifest.json'
        $receipt = Read-EfesHostManifest $root
    } catch { $receipt = $null }
    if (-not $receipt -or $receipt.profile.wiring -ne 'codex-v1') {
        $rows.Add((New-EfesCapability 'release:efes' 'required' $expectedPin 'no v1 receipt' 'Receipt preflight' 'BLOCKED' 'Apply the approved Windows Codex bootstrap or review the invalid receipt.'))
        return New-EfesReadyReport $rows 'not-run'
    }
    $recorded = if ($receipt.upstream.commit -match '\A[0-9a-f]{40}\z') { [string]$receipt.upstream.commit } else { 'unknown' }
    if ($recorded -ne $expectedPin) {
        $rows.Add((New-EfesCapability 'release:efes' 'required' $expectedPin $recorded 'Receipt pin comparison' 'MISMATCH' 'Apply the approved commit and verify again.'))
        return New-EfesReadyReport $rows 'not-run'
    }
    if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1)) {
        $rows.Add((New-EfesCapability 'release:efes' 'required' $expectedPin $recorded 'Pinned Check requires Git' 'BLOCKED' 'Make Git for Windows available on PATH and verify again.'))
        return New-EfesReadyReport $rows 'not-run'
    }
    $check = $null
    try { $check = & $Installer -Path $root -ExpectedCommit $expectedPin -Offline -Mode Check } catch { }
    if ($check.Status -ne 'planned' -or $check.Source.Provenance -ne 'verified' -or $check.Source.Commit -ne $expectedPin) {
        $rows.Add((New-EfesCapability 'release:efes' 'required' $expectedPin $recorded 'Pinned Check did not complete' 'BLOCKED' `
            'Review installer access, receipt compatibility, and interrupted setup with the approved Apply command.'))
        return New-EfesReadyReport $rows 'not-run'
    }
    $versionPattern = '\A[0-9]+\.[0-9]+\.[0-9]+(?:[-+][0-9A-Za-z.-]+)?\z'
    $expectedVersion = if ($check.Source.Version -match $versionPattern) { $check.Source.Version } else { 'unknown' }
    $recordedVersion = if ($receipt.upstream.version -match $versionPattern) { $receipt.upstream.version } else { 'unknown' }
    $recordedRef = if ($receipt.upstream.ref -cmatch '\A(?:[0-9a-f]{40}|refs/tags/v[0-9]+\.[0-9]+\.[0-9]+)\z') { $receipt.upstream.ref } else { 'unverified ref' }
    $refMatches = $recordedRef -ceq $expectedPin -or $recordedRef -ceq "refs/tags/v$expectedVersion"
    $releaseStatus = if ($expectedVersion -eq 'unknown' -or $expectedVersion -cne $recordedVersion -or -not $refMatches) { 'MISMATCH' } else { 'PASS' }
    $releaseAction = if ($releaseStatus -ne 'PASS') { 'Reapply the approved release so the receipt records its version and ref, then verify again.' }
    $rows.Add((New-EfesCapability 'release:efes' 'required' "$expectedVersion @ $expectedPin" "$recordedVersion @ $recorded ($recordedRef)" `
        'Pinned Check compared the source object and installed receipt' $releaseStatus $releaseAction))
    $rows.Add((Get-EfesHandoffCapability $root $receipt.profile))

    $identities = @{}
    foreach ($identity in $check.UpdatePlan.ComponentIdentities) { $identities[$identity.Id] = $identity }
    $rulesFile = Join-Path $root 'AGENTS.md'
    $rules = if ($identities['instructions:AGENTS.md'].Status -eq 'match' -and (Get-Item -LiteralPath $rulesFile).Length -le 262144) {
        [IO.File]::ReadAllText($rulesFile)
    }
    $native = Invoke-EfesCodexProbe $root $rules
    $runtimeAction = if ($native.Status -eq 'BLOCKED') { 'Make Codex for Windows available on PATH in the project shell.' }
                     elseif ($native.Status -ne 'PASS') { 'Use a Codex build with the stdio app-server metadata methods and verify again.' }
    $runtimeProbe = if ($native.Status -eq 'PASS') { 'Native app-server initialize response' }
                    elseif ($native.Status -eq 'BLOCKED') { 'Codex executable lookup' } else { 'Native probe did not complete' }
    $rows.Add((New-EfesCapability 'runtime:codex' 'required' 'native Codex app-server' $native.Version $runtimeProbe $native.Status $runtimeAction))

    $authStatus = if ($native.Status -ne 'PASS') { 'BLOCKED' }
                  elseif ($null -eq $native.AuthRequired) { 'FAILED' }
                  elseif (-not $native.AuthRequired) { 'NOT APPLICABLE' }
                  elseif ($native.AuthPresent) { 'PASS' } else { 'BLOCKED' }
    $authRequirement = if ($authStatus -eq 'NOT APPLICABLE') { 'not_applicable' } else { 'required' }
    $authAction = if ($authStatus -in @('FAILED', 'BLOCKED')) { 'Check sign-in in Codex and rerun verification.' }
    $authObserved = if ($authStatus -eq 'NOT APPLICABLE') { 'not required' }
                    elseif ($native.AuthPresent) { 'present' } else { 'unconfirmed' }
    $rows.Add((New-EfesCapability 'runtime:codex-auth' $authRequirement 'provider authentication when required' $authObserved 'account/read without token refresh' $authStatus $authAction))

    $optional = @('skill:frontend-design', 'skill:remotion-best-practices', 'skill:webapp-testing')
    $lastWrite = [IO.File]::GetLastWriteTimeUtc($manifestPath)
    $graphifySkill = $null
    foreach ($item in $check.UpdatePlan.Items) {
        $id = $item.Id
        if ($id -eq 'instructions:CLAUDE.md') {
            $rows.Add((New-EfesCapability $id 'not_applicable' 'Claude project instruction import' 'not probed' 'Windows Codex profile' 'NOT APPLICABLE'))
            continue
        }
        $isRules = $id -eq 'instructions:AGENTS.md'
        $name = $id -replace '^skill:', ''
        $requirement = if ($id -in $optional) { 'optional' } else { 'required' }
        $observed = @{}
        $expected = @{}
        $probe = if ($isRules) { 'Codex debug prompt-input for root AGENTS.md' } else { 'Codex skills/list with forced reload for the exact repo path' }
        $next = ''
        $entryRelative = ".agents/skills/$name/SKILL.md"
        $entryPath = Join-Path $root $entryRelative
        $discovered = @($native.Skills | Where-Object { $_.enabled -eq $true -and $_.scope -eq 'repo' -and $_.name -ceq $name -and (Test-EfesProbePath $_.path $entryPath) })

        if ($item.State -eq 'excluded') {
            if ($isRules -or $discovered.Count) {
                $status = 'CONFLICT'; $requirement = 'required'
                $next = 'Review the required rule or the still-enabled excluded project skill, then reconcile the profile and verify again.'
            } else {
                $status = 'NOT APPLICABLE'; $requirement = 'not_applicable'
                if ($item.PresentPaths.Count) { $next = 'Review preserved excluded files if the client exposes them.' }
            }
            $probe = if ($discovered.Count) { 'Excluded repo path is still enabled in skills/list' }
                     elseif ($item.PresentPaths.Count) { 'Excluded files preserved; no enabled repo path confirmed' }
                     else { 'Profile excludes this component' }
        } elseif ($item.State -eq 'obsolete') {
            $status = 'CONFLICT'; $requirement = 'optional'; $next = 'Review the preserved obsolete component.'
        } else {
            $identity = $identities[$id]
            foreach ($key in $identity.Expected.Keys) {
                if (-not $isRules -and $key -notlike '.agents/skills/*') { continue }
                $expected[$key] = $identity.Expected[$key]
                if ($identity.Observed.ContainsKey($key)) { $observed[$key] = $identity.Observed[$key] }
            }
            $expectedDigest = Get-EfesIdentityDigest $expected
            $observedDigest = Get-EfesIdentityDigest $observed
            if (-not $expected.Count -or $expectedDigest -cne $observedDigest) {
                $status = if ($item.State -in @('unknown', 'locally_modified')) { 'CONFLICT' }
                          elseif ($observed.Count -and $observed.Count -eq $expected.Count) { 'MISMATCH' } else { 'BLOCKED' }
                $next = 'Review the observed project files and reconcile them with the approved pin, then verify again.'
            } elseif ($native.Status -eq 'BLOCKED') {
                $status = 'BLOCKED'; $next = 'Make the native Codex probe available and verify again.'
            } elseif (($isRules -and -not $native.RulesLoaded) -or (-not $isRules -and (-not $native.Discovery -or -not $discovered.Count))) {
                $status = 'FAILED'; $next = 'Check Codex project trust and the project-local path, reopen the chat, and verify again.'
            } else {
                $status = 'PASS'
                foreach ($key in $expected.Keys) {
                    $modified = [IO.File]::GetLastWriteTimeUtc((Join-Path $root $key))
                    if ($lastWrite -lt $modified) { $lastWrite = $modified }
                }
            }
        }
        if ($id -eq 'skill:efes-code-map') { $graphifySkill = $status }
        $rows.Add((New-EfesCapability $id $requirement (Get-EfesIdentityDigest $expected) (Get-EfesIdentityDigest $observed) $probe $status $next))
    }

    $freshnessStatus = if ($native.Status -ne 'PASS') { 'BLOCKED' }
        elseif (-not (Test-EfesProbePath $native.ActiveRoot $root) -or $native.CreatedAt -le ([DateTimeOffset]$lastWrite).ToUnixTimeSeconds()) { 'RESTART REQUIRED' }
        else { 'PASS' }
    $freshnessAction = if ($freshnessStatus -ne 'PASS') { 'Open a new Codex chat at this project root, then run verification again.' }
    $freshnessObserved = if ($freshnessStatus -eq 'PASS') { 'fresh chat at this root' } else { 'fresh chat unconfirmed' }
    $rows.Add((New-EfesCapability 'runtime:codex-chat' 'required' 'project chat started after installed rules and skills' $freshnessObserved `
        'thread/read root and creation time' $freshnessStatus $freshnessAction))

    if ($receipt.profile.founderEnabled -eq $true -and -not ($check.UpdatePlan.Items | Where-Object Id -eq 'skill:founder')) {
        $rows.Add((New-EfesCapability 'skill:founder' 'required' 'selected Founder skill' 'missing from catalog' 'Profile selection check' 'BLOCKED' `
            'Use an approved release that supplies Founder or opt out, then verify again.'))
    }

    if (-not $receipt.profile.graphifyEnabled -or $check.UpdatePlan.ExcludedComponents -contains 'skill:efes-code-map') {
        $rows.Add((New-EfesCapability 'runtime:graphify' 'not_applicable' 'Graphify off or excluded by profile' 'not probed' 'Profile selection check' 'NOT APPLICABLE'))
    } elseif ($graphifySkill -ne 'PASS') {
        $rows.Add((New-EfesCapability 'runtime:graphify' 'required' 'approved map wrapper and local CLI' '' 'Wrapper readiness gate' 'BLOCKED' `
            'Reconcile the approved Graphify wrapper and verify again, or opt out of Graphify.'))
    } else {
        $rows.Add((Get-EfesGraphifyCapability $root))
    }
    New-EfesReadyReport $rows $native.EvidenceSource
}
