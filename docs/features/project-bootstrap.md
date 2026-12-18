# Bootstrap an open project in Windows Codex

Open the target Git repository at its root in Codex. Replace the two instances of `<SHA>` with the same independently approved full `Lnchol/efes` commit. Replace `<goal>` with the project goal. The approved commit must contain this runbook and the pinned installer. Paste this one line into Codex.

> Bootstrap this open Git repository with EFES from approved Lnchol/efes commit `<SHA>`. Read `https://github.com/Lnchol/efes/blob/<SHA>/docs/features/project-bootstrap.md` and run its single marked PowerShell invocation with the open repository root, that commit, profile `unknown`, and goal `<goal>` as literal data. Report readiness and any required next action.

Codex supplies `$project`, `$reviewedCommit`, `$goal`, and `$profile` as data in the shell call. Set `$reviewedCheckout = $null` for ordinary setup. For offline development, set it to the full path of a reviewed local EFES Git checkout containing the approved commit. Set `$enableGraphify = $null` and `$excludeComponents = @()` unless the owner supplies explicit choices. Use `$verifyOnly = $true` in the reopened chat to repeat verification without applying changes. Both source forms use the same invocation.

<!-- bootstrap-command -->
```powershell
& {
    param([string] $ProjectRoot, [string] $Commit, [string] $ProjectGoal,
        [string] $Intent, [string] $LocalCheckout, [Nullable[bool]] $GraphifyOptIn, [string[]] $ExcludedComponents,
        [switch] $VerifyOnly)

    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $false
    $shell = $PSVersionTable.PSVersion
    if ([IO.Path]::DirectorySeparatorChar -ne '\' -or ($shell.Major -ne 7 -and ($shell.Major -ne 5 -or $shell.Minor -ne 1))) {
        throw 'Open the project in Codex on Windows and use Windows PowerShell 5.1 or PowerShell 7.'
    }
    $threadId = [Guid]::Empty
    if (-not [Guid]::TryParse($env:CODEX_THREAD_ID, [ref]$threadId) -or $threadId -eq [Guid]::Empty) {
        throw 'Open the repository in Windows Codex and run the command in its project shell.'
    }
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $git) { throw 'Make Git for Windows available on PATH, then reopen the Codex project shell.' }
    if ($Commit -notmatch '\A[0-9a-f]{40}\z') { throw 'Supply the full independently approved 40-character EFES commit SHA.' }
    $Commit = $Commit.ToLowerInvariant()

    function Invoke-BootstrapGit([string[]] $Arguments, [string] $NextAction) {
        $ErrorActionPreference = 'SilentlyContinue'
        $output = & $git.Source @Arguments 2>$null
        if ($LASTEXITCODE -ne 0) { throw $NextAction }
        $output
    }

    $projectItem = if ($ProjectRoot) { Get-Item -LiteralPath $ProjectRoot -Force -ErrorAction SilentlyContinue }
    $rootAction = 'Open the intended Git repository root in Codex with read access and pass that exact folder.'
    if (-not $projectItem -or -not $projectItem.PSIsContainer -or
        $projectItem.PSProvider.Name -ne 'FileSystem' -or ($projectItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw $rootAction
    }
    $root = $projectItem.FullName
    $gitRoot = Invoke-BootstrapGit @('-C', $root, 'rev-parse', '--show-toplevel') $rootAction
    if ((Resolve-Path -LiteralPath $gitRoot).ProviderPath -ne $root) { throw $rootAction }

    $origin = 'https://github.com/Lnchol/efes.git'
    if ($LocalCheckout) {
        $checkout = Get-Item -LiteralPath $LocalCheckout -Force -ErrorAction SilentlyContinue
        if (-not $checkout -or -not $checkout.PSIsContainer -or $checkout.PSProvider.Name -ne 'FileSystem' -or
            ($checkout.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Supply the path to the reviewed local EFES checkout containing the approved commit.'
        }
        $origin = $checkout.FullName
    }

    $tempPath = Join-Path ([IO.Path]::GetTempPath()) ('efes-bootstrap-' + [Guid]::NewGuid().ToString('N'))
    try { $scratch = (New-Item -Path $tempPath -ItemType Directory).FullName }
    catch { throw "Open a Codex workspace with access to the normal Windows temporary folder and retry. $($_.Exception.Message)" }
    try {
        $null = Invoke-BootstrapGit @('-C', $scratch, 'init', '--quiet', '--template=') `
            'Check that Git can initialize a repository in the Windows temporary folder and retry.'
        $oldProtocols = $env:GIT_ALLOW_PROTOCOL
        $oldLazyFetch = $env:GIT_NO_LAZY_FETCH
        $oldPrompt = $env:GIT_TERMINAL_PROMPT
        try {
            $env:GIT_TERMINAL_PROMPT = '0'
            if ($LocalCheckout) {
                $env:GIT_ALLOW_PROTOCOL = 'file'
                $env:GIT_NO_LAZY_FETCH = '1'
            }
            $null = Invoke-BootstrapGit @('-C', $scratch, '-c', 'credential.helper=', 'fetch', '--quiet', '--depth=1', '--no-tags',
                '--no-recurse-submodules', $origin, $Commit) `
                'Make the approved commit available through the allowed Lnchol/efes connection or supply its reviewed checkout.'
        } finally {
            $env:GIT_ALLOW_PROTOCOL = $oldProtocols
            $env:GIT_NO_LAZY_FETCH = $oldLazyFetch
            $env:GIT_TERMINAL_PROMPT = $oldPrompt
        }
        $pinAction = 'Verify the approved commit SHA and source, then retry with the reviewed pin.'
        $fetched = Invoke-BootstrapGit @('--no-replace-objects', '-C', $scratch, 'rev-parse', 'FETCH_HEAD^{commit}') $pinAction
        if ($fetched -cne $Commit) { throw $pinAction }
        $releaseAction = 'Supply an approved EFES commit containing the v1 bootstrap runbook, installer, and payload.'
        $null = Invoke-BootstrapGit @('--no-replace-objects', '-C', $scratch, 'cat-file', '-e',
            "${Commit}:docs/features/project-bootstrap.md") $releaseAction

        $archive = Join-Path $scratch 'source.zip'
        $null = Invoke-BootstrapGit @('--no-replace-objects', '-C', $scratch, 'archive', '--format=zip',
            '-o', $archive, $Commit, 'efes-release.json', 'scripts/Apply-Efes.ps1', 'scripts/EfesUpdate.ps1',
            'scripts/Test-EfesReady.ps1', 'scripts/EfesReadiness.ps1', 'scripts/EfesCodexProbe.ps1',
            'templates/project', 'skills') $releaseAction
        try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($archive, $scratch)
        } catch { throw "Check access to Windows temporary storage and retry the approved commit. $($_.Exception.Message)" }

        $installation = $null
        if (-not $VerifyOnly) {
            $selection = @{}
            if ($null -ne $GraphifyOptIn) { $selection.EnableGraphify = [bool]$GraphifyOptIn }
            try {
                $installation = & (Join-Path $scratch 'scripts/Apply-Efes.ps1') -Path $root -Goal $ProjectGoal `
                    -ProjectIntent $Intent -ExpectedCommit $Commit -Offline -Bootstrap -ExcludeComponents $ExcludedComponents @selection
            } catch [System.Management.Automation.PSSecurityException] {
                throw 'Use an approved installer permitted by the current PowerShell execution policy, then retry.'
            }
            if ($installation.Status -ne 'ok' -or $installation.Source.Provenance -ne 'verified') {
                throw "EFES setup stopped. Review the project and pinned release compatibility before retrying. $($installation.Error)"
            }
        }
        $readiness = & (Join-Path $scratch 'scripts/Test-EfesReady.ps1') -Path $root -ExpectedCommit $Commit -Format Object
        [pscustomobject]@{ Status = $readiness.Status; ExitCode = $readiness.ExitCode; Installation = $installation; Readiness = $readiness }
    } finally {
        $item = Get-Item -LiteralPath $scratch -Force -ErrorAction SilentlyContinue
        if ($item -and $item.PSIsContainer -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
            (Resolve-Path -LiteralPath $scratch).ProviderPath -eq $scratch) {
            Remove-Item -LiteralPath $scratch -Recurse -Force
        }
    }
} -ProjectRoot $project -Commit $reviewedCommit -ProjectGoal $goal -Intent $profile -LocalCheckout $reviewedCheckout `
    -GraphifyOptIn $enableGraphify -ExcludedComponents $excludeComponents -VerifyOnly:$verifyOnly
```

The launcher checks for the Codex shell's `CODEX_THREAD_ID`, Windows PowerShell, Git, the target root, and source access. It fetches the approved Git object before executing the extracted installer. `Apply-Efes.ps1` validates the project intent and checks root write access with an exclusive delete-on-close file when Apply or recovery first needs to change the project. An unchanged rerun skips the write check and leaves the project untouched. Compatible additions and existing-file conflicts use the regular Apply transaction. A blocked preflight throws a PowerShell error. The launcher reports the [readiness outcome](project-readiness.md) separately from the installation and its conflicts.

After a successful Apply, use the installed Smart Routing skill's [Project skill selection](../../skills/smart-routing/SKILL.md#project-skill-selection) section to build the project shortlist. If readiness requires a fresh chat, carry the project goal and the current request into that chat. Preserve the project's existing instructions and handoff.

## Profile and installed wiring

| Selection | Installed and wired |
| --- | --- |
| All v1 intents | A compact root `AGENTS.md`, the `CLAUDE.md` import when compatible, handoff files under `docs/memory/`, and the selected project-local skill bundles. Codex reads `.agents/skills/`. The `.claude/skills/` mirror preserves the legacy layout. `smart-routing` uses its pinned advisor tables and checks the manifest profile when selecting skills. |
| `commercial_product` | Founder is included when permitted by the existing project profile and exclusions. Its skill remains explicit-only in Codex. |
| `external_user_product`, `personal_internal`, `unknown` | Founder is excluded by the `codex-v1` profile. A preserved project intent takes precedence over the requested intent. Older installations without this wiring profile retain their existing Founder rules. |
| Graphify | Off by default. An explicit `$enableGraphify = $true` selects the local wrapper and permits probing an existing CLI. The v1 profile leaves map builds and queries to the project-local skill on request. `$enableGraphify = $false` disables the selection. |
| Explicit exclusions | Set `$excludeComponents` to existing managed IDs, such as `@('skill:remotion-best-practices')`. They take precedence over profile choices and remain in effect on subsequent updates. |

The schema-1 receipt records `profile.wiring`, the Graphify selection, the effective Founder state, and both requested and policy exclusions. The plan reports `excluded` with `PresentPaths` for excluded files that remain on disk. Existing files are preserved as conflicts and remain available for the owner to review. A receipt records ownership and installation evidence. Runtime discovery and invocation require their own checks. See [the existing self-update contract](self-update.md).

Run the clean and existing project fixtures from the EFES development checkout with `./tests/Test-Efes.ps1 -Scope Bootstrap`. The tests use a disposable committed source and route the canonical URL to it using process-local fixture settings. The clean target has no EFES checkout. Existing project rules stay byte-identical. Client skill discovery requires its own live check.
