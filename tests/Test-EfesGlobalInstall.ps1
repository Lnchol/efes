$ErrorActionPreference = 'Stop'
$source = Split-Path -Parent $PSScriptRoot
$installer = Join-Path $source 'scripts/Install-EfesGlobal.ps1'
$skillFile = Join-Path $source 'skills/efes-install/SKILL.md'
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('efes-global-test-' + [Guid]::NewGuid().ToString('N'))

function Assert-True($Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}

try {
    # 1. Validate SKILL.md exists and YAML frontmatter is strictly under 500 characters.
    Assert-True ([IO.File]::Exists($skillFile)) 'skills/efes-install/SKILL.md must exist.'
    $skillText = [IO.File]::ReadAllText($skillFile, [Text.UTF8Encoding]::new($false))
    $fmMatch = [regex]::Match($skillText, '(?ms)^---\r?\n(.*?)\r?\n---')
    Assert-True $fmMatch.Success 'SKILL.md must have YAML frontmatter.'
    Assert-True ($fmMatch.Value.Length -lt 500) "SKILL.md frontmatter must be < 500 chars (got $($fmMatch.Value.Length))."
    Assert-True ($fmMatch.Groups[1].Value -match '(?m)^name:\s*efes-install\s*$') 'SKILL.md frontmatter must declare name: efes-install.'
    Assert-True ($fmMatch.Groups[1].Value -match '(?m)^description:\s*.+$') 'SKILL.md frontmatter must declare a description.'
    Assert-True ($fmMatch.Groups[1].Value -match 'implement efes') 'SKILL.md description must trigger on "implement efes".'

    $fakeHome = Join-Path $tempRoot 'home'
    $fakeConfigRoot = Join-Path $tempRoot 'localappdata'
    $null = [IO.Directory]::CreateDirectory($fakeHome)
    $null = [IO.Directory]::CreateDirectory($fakeConfigRoot)

    # Plant sibling skills that must never be touched by install or uninstall.
    $agentsSiblingDir = Join-Path $fakeHome '.agents/skills/other-skill'
    $claudeSiblingDir = Join-Path $fakeHome '.claude/skills/other-skill'
    $null = [IO.Directory]::CreateDirectory($agentsSiblingDir)
    $null = [IO.Directory]::CreateDirectory($claudeSiblingDir)
    [IO.File]::WriteAllText((Join-Path $agentsSiblingDir 'SKILL.md'), "sibling-agents`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $claudeSiblingDir 'SKILL.md'), "sibling-claude`n", [Text.UTF8Encoding]::new($false))

    # 2. DryRun writes nothing and returns planned status.
    $dry = & $installer -StarterPath $source -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot -DryRun
    Assert-True ($dry.Status -eq 'planned') "Expected DryRun Status 'planned', got '$($dry.Status)'."
    Assert-True ($dry.Action -eq 'install') "Expected DryRun Action 'install', got '$($dry.Action)'."
    Assert-True ($dry.InstalledTargets.Count -eq 2) 'Expected 2 default targets (Agents, Claude).'
    $agentsTarget = Join-Path $fakeHome '.agents/skills/efes-install'
    $claudeTarget = Join-Path $fakeHome '.claude/skills/efes-install'
    $geminiTarget = Join-Path $fakeHome '.gemini/config/skills/efes-install'
    $configFile = Join-Path $fakeConfigRoot 'EFES/config.json'
    Assert-True (-not [IO.Directory]::Exists($agentsTarget)) 'DryRun must not create .agents target.'
    Assert-True (-not [IO.Directory]::Exists($claudeTarget)) 'DryRun must not create .claude target.'
    Assert-True (-not [IO.Directory]::Exists($geminiTarget)) 'DryRun must not create .gemini target.'
    Assert-True (-not [IO.File]::Exists($configFile)) 'DryRun must not create config.json.'

    # 3. Install writes .agents and .claude copies (never .gemini/config/skills) and BOM-free config.json.
    $inst = & $installer -StarterPath $source -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot
    Assert-True ($inst.Status -eq 'ok') "Expected Status 'ok', got '$($inst.Status)'."
    Assert-True ($inst.Action -eq 'install') "Expected Action 'install', got '$($inst.Action)'."
    Assert-True ($inst.InstalledTargets.Count -eq 2) 'Expected 2 installed targets.'
    Assert-True ([IO.File]::Exists((Join-Path $agentsTarget 'SKILL.md'))) 'Missing .agents/skills/efes-install/SKILL.md.'
    Assert-True ([IO.File]::Exists((Join-Path $claudeTarget 'SKILL.md'))) 'Missing .claude/skills/efes-install/SKILL.md.'
    Assert-True (-not [IO.Directory]::Exists($geminiTarget)) 'Must NOT install to .gemini/config/skills/.'
    Assert-True ([IO.File]::Exists($configFile)) 'Missing config.json.'

    $configBytes = [IO.File]::ReadAllBytes($configFile)
    $hasBom = ($configBytes.Length -ge 3 -and $configBytes[0] -eq 0xEF -and $configBytes[1] -eq 0xBB -and $configBytes[2] -eq 0xBF)
    Assert-True (-not $hasBom) 'config.json must be UTF-8 without BOM.'
    $configText = [Text.UTF8Encoding]::new($false).GetString($configBytes)
    $configJson = ConvertFrom-Json -InputObject $configText
    Assert-True ($configJson.schemaVersion -eq 1) 'config.json schemaVersion must be 1.'
    Assert-True ($configJson.starterPath -eq ([IO.Path]::GetFullPath($source))) 'config.json starterPath mismatch.'

    # 4. Repeat run is idempotent and returns Action = 'unchanged'.
    $repeat = & $installer -StarterPath $source -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot
    Assert-True ($repeat.Status -eq 'ok') "Expected repeat Status 'ok', got '$($repeat.Status)'."
    Assert-True ($repeat.Action -eq 'unchanged') "Expected repeat Action 'unchanged', got '$($repeat.Action)'."
    Assert-True ($repeat.InstalledTargets.Count -eq 2) 'Expected 2 targets on repeat run.'

    # 4b. Overwrite existing files with a new StarterPath (exercises [IO.File]::Replace on PS 5.1 and pwsh 7).
    $altStarter = Join-Path $tempRoot 'alt-starter'
    $altSkillDir = Join-Path $altStarter 'skills/efes-install'
    $null = [IO.Directory]::CreateDirectory($altSkillDir)
    $altSkillBody = "---`nname: efes-install`ndescription: Alt starter to implement efes.`n---`n# Alt`n"
    [IO.File]::WriteAllText((Join-Path $altSkillDir 'SKILL.md'), $altSkillBody, [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $agentsTarget 'SKILL.md'), "modified-agents`n", [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $claudeTarget 'SKILL.md'), "modified-claude`n", [Text.UTF8Encoding]::new($false))
    $upgrade = & $installer -StarterPath $altStarter -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot
    Assert-True ($upgrade.Status -eq 'ok') "Expected upgrade Status 'ok', got '$($upgrade.Status)'."
    Assert-True ($upgrade.Action -eq 'install') "Expected upgrade Action 'install', got '$($upgrade.Action)'."
    Assert-True (([IO.File]::ReadAllText((Join-Path $agentsTarget 'SKILL.md'), [Text.UTF8Encoding]::new($false))) -ceq $altSkillBody) 'Upgrade must replace modified .agents SKILL.md.'
    Assert-True (([IO.File]::ReadAllText((Join-Path $claudeTarget 'SKILL.md'), [Text.UTF8Encoding]::new($false))) -ceq $altSkillBody) 'Upgrade must replace modified .claude SKILL.md.'
    $upgradedCfg = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($configFile, [Text.UTF8Encoding]::new($false)))
    Assert-True ($upgradedCfg.starterPath -eq ([IO.Path]::GetFullPath($altStarter))) 'Upgrade must update config.json starterPath.'

    # 5. Uninstall DryRun leaves files in place.
    $unDry = & $installer -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot -Uninstall -DryRun
    Assert-True ($unDry.Status -eq 'planned') 'Expected uninstall DryRun Status planned.'
    Assert-True ($unDry.Action -eq 'uninstall') 'Expected uninstall DryRun Action uninstall.'
    Assert-True ([IO.Directory]::Exists($agentsTarget)) 'Uninstall DryRun must not delete .agents target.'
    Assert-True ([IO.File]::Exists($configFile)) 'Uninstall DryRun must not delete config.json.'

    # 5b. Partial uninstall removes only requested target and preserves config.json while another target remains.
    $unClaudeDry = & $installer -Targets Claude -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot -Uninstall -DryRun
    Assert-True ($unClaudeDry.Status -eq 'planned' -and $unClaudeDry.Action -eq 'uninstall') 'Expected partial uninstall DryRun planned/uninstall.'
    Assert-True ([IO.Directory]::Exists($claudeTarget) -and [IO.File]::Exists($configFile)) 'Partial uninstall DryRun must not delete files.'

    $unClaude = & $installer -Targets Claude -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot -Uninstall
    Assert-True ($unClaude.Status -eq 'ok' -and $unClaude.Action -eq 'uninstall') 'Expected partial uninstall Claude ok/uninstall.'
    Assert-True (-not [IO.Directory]::Exists($claudeTarget)) 'Partial uninstall must remove .claude/skills/efes-install.'
    Assert-True ([IO.Directory]::Exists($agentsTarget)) 'Partial uninstall Claude must preserve .agents/skills/efes-install.'
    Assert-True ([IO.File]::Exists($configFile)) 'Partial uninstall Claude must preserve config.json while Agents remains installed.'

    # 6. Removing the last remaining target deletes config.json and empty EFES dir without touching sibling skills.
    $un = & $installer -Targets Agents -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot -Uninstall
    Assert-True ($un.Status -eq 'ok') "Expected uninstall Status 'ok', got '$($un.Status)'."
    Assert-True ($un.Action -eq 'uninstall') "Expected uninstall Action 'uninstall', got '$($un.Action)'."
    Assert-True ($un.InstalledTargets.Count -eq 0) 'Expected empty InstalledTargets after uninstall.'
    Assert-True (-not [IO.Directory]::Exists($agentsTarget)) 'Uninstall must remove .agents/skills/efes-install.'
    Assert-True (-not [IO.Directory]::Exists($claudeTarget)) 'Uninstall must remove .claude/skills/efes-install.'
    Assert-True (-not [IO.File]::Exists($configFile)) 'Uninstall must remove config.json once no targets remain.'
    Assert-True (-not [IO.Directory]::Exists((Join-Path $fakeConfigRoot 'EFES'))) 'Uninstall must remove empty EFES config dir.'
    Assert-True ([IO.File]::Exists((Join-Path $agentsSiblingDir 'SKILL.md'))) 'Uninstall must preserve sibling .agents skill.'
    Assert-True ([IO.File]::Exists((Join-Path $claudeSiblingDir 'SKILL.md'))) 'Uninstall must preserve sibling .claude skill.'

    # 7. Repeat uninstall is idempotent.
    $unRepeat = & $installer -HomeOverride $fakeHome -ConfigRootOverride $fakeConfigRoot -Uninstall
    Assert-True ($unRepeat.Status -eq 'ok') 'Expected repeat uninstall Status ok.'
    Assert-True ($unRepeat.Action -eq 'unchanged') 'Expected repeat uninstall Action unchanged.'

    # 8. Reject reparse point (junction) on target path on Windows.
    if ($env:OS -eq 'Windows_NT') {
        $jHome = Join-Path $tempRoot 'jhome'
        $jCfg = Join-Path $tempRoot 'jcfg'
        $jReal = Join-Path $tempRoot 'jreal'
        $jParent = Join-Path $jHome '.agents/skills'
        $jLink = Join-Path $jParent 'efes-install'
        $null = [IO.Directory]::CreateDirectory($jReal)
        $null = [IO.Directory]::CreateDirectory($jCfg)
        $null = [IO.Directory]::CreateDirectory($jParent)
        $null = New-Item -ItemType Junction -Path $jLink -Target $jReal
        try {
            $threw = $false
            try {
                $null = & $installer -StarterPath $source -HomeOverride $jHome -ConfigRootOverride $jCfg
            } catch {
                $threw = $_.Exception.Message -match 'reparse point'
            }
            Assert-True $threw 'Installer must reject a reparse point at the target path.'
        } finally {
            if ([IO.Directory]::Exists($jLink)) {
                [IO.Directory]::Delete($jLink)
            }
        }
    }

    Write-Output 'Test-EfesGlobalInstall: PASS'
} finally {
    if ([IO.Directory]::Exists($tempRoot)) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
