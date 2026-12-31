$ErrorActionPreference = 'Stop'
$setup = Join-Path $PSScriptRoot '../scripts/Apply-Efes.ps1'
$root = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ('portable-' + [guid]::NewGuid().ToString('N')))).FullName
function Assert-Check($ok,$msg) { if (!$ok) { throw $msg } }
try {
    $file = Join-Path $root AGENTS.md
    [IO.File]::WriteAllText($file,'Existing Python project.')
    $preview = & $setup -Path $root -DryRun -ResolveConflicts Overwrite
    Assert-Check (($preview.UpdatePlan.Items | Where-Object Id -eq 'instructions:AGENTS.md').Action -eq 'overwrite') 'Missing overwrite warning'
    Assert-Check ($preview.FilePlan.Path -contains 'AGENTS.md' -and !(Test-Path "$root/docs")) 'Preview touched project or missed file'
    [IO.File]::AppendAllText($file,' Changed.')
    $caught = $false
    try { & $setup -Path $root -ResolveConflicts Overwrite -ExpectedPlan $preview.PlanHash } catch { $caught = $_ -match 'changed' }
    Assert-Check ($caught -and !(Test-Path "$root/docs")) 'Stale approval accepted'
    $p = & $setup -Path $root -DryRun -ResolveConflicts Merge
    $a = & $setup -Path $root -ResolveConflicts Merge -ExpectedPlan $p.PlanHash
    Assert-Check ($a.PlanHash -eq $p.PlanHash -and $a.Readiness -eq 'UNVERIFIED') 'Plan mismatch'
    foreach ($entry in $p.FilePlan) {
        Assert-Check ((Get-FileHash -LiteralPath (Join-Path $root $entry.Path)).Hash -eq $entry.After) "Wrong hash $($entry.Path)"
    }
    Assert-Check (@(Get-ChildItem "$root/.agents/skills" -Directory).Count -eq 2) 'Expected two skills'
    $again = & $setup -Path $root -DryRun
    Assert-Check (!$again.Conflicts -and !$again.FilePlan) "Merged block should be current. Conflicts $($again.Conflicts) writes $($again.FilePlan.Path)"
    $fresh = [IO.Directory]::CreateDirectory("$root/fresh").FullName
    $a = & $setup -Path $fresh -ExcludeComponents skill:smart-routing
    Assert-Check ((Get-Content "$fresh/AGENTS.md" -Raw) -notmatch 'Start-Session|Only use Python') 'Missing dependency or personal preference'
    $a = & $setup -Path $fresh -IncludeComponents skill:smart-routing
    Assert-Check (Test-Path "$fresh/.agents/skills/smart-routing/Start-Session.ps1") 'Re-enable failed'
    $a = & $setup -Path $fresh -ExcludeComponents skill:smart-routing
    Assert-Check ($a.Readiness -eq 'DEGRADED') 'Excluded files still discoverable'
    $doctor = Join-Path $PSScriptRoot '../scripts/Efes.ps1'
    $health = & $doctor doctor -Path $fresh
    Assert-Check ($health.Status -eq 'DEGRADED' -and $health.Session -eq 'UNKNOWN') 'False readiness'
    $prune = & $setup -Path $fresh -PruneExcluded -DryRun
    $done = & $setup -Path $fresh -PruneExcluded -ExpectedPlan $prune.PlanHash
    Assert-Check (!(Test-Path "$fresh/.agents/skills/smart-routing/SKILL.md") -and $done.Transaction.Backup) 'Reversible prune failed'
    $custom = "$root/.agents/skills/efes-code-map/SKILL.md"
    [IO.File]::AppendAllText($custom,'Custom edits')
    $u = & $doctor uninstall -Path $root
    Assert-Check ($u.Status -eq 'planned' -and (Test-Path $custom)) 'Uninstall preview mutated project'
    $removed = & $doctor uninstall -Path $root -ExpectedPlan $u.PlanHash
    Assert-Check ((Test-Path $custom) -and (Test-Path "$root/docs/memory/context.md") -and
        (Get-Content $file -Raw) -match 'Existing Python' -and (Get-Content $file -Raw) -notmatch 'EFES:START' -and
        !(Test-Path "$root/.agents/skills/smart-routing/SKILL.md")) 'Uninstall ownership violation'
    $undo = & $doctor rollback -Path $root -Backup $removed.Transaction.Backup -Apply
    Assert-Check ($undo.Applied -and (Test-Path "$root/.agents/skills/smart-routing/SKILL.md")) 'Rollback failed'
    $cp = "$root/.agents/skills/smart-routing/Checkpoint.ps1"
    & $cp -Path $root -Action Save -Task repair -Objective 'Repair' -Completed 'Built' -Verified 'Unit tests' -Blockers 'Missing fixture' -Next 'Inspect diff' -Files AGENTS.md
    $resume = & $cp -Path $root -Task repair
    Assert-Check ($resume.completed -eq 'Built' -and !$resume.stale -and $resume.verified -eq 'Unit tests') 'Checkpoint lost verification'
    & $cp -Path $root -Task repair -Action Finish
    $budget = & "$root/.agents/skills/smart-routing/Check-SkillBudget.ps1" -Path $root -Client Codex -Force | ConvertFrom-Json
    Assert-Check ($budget.coverage -eq 'partial' -and $budget.status -ne 'OK') 'Incomplete metadata counted as verified'
    $rules = [IO.File]::ReadAllText($file)
    [IO.File]::WriteAllText($file,$rules.Replace('# Project instructions','# Local edit'))
    $edited = & $setup -Path $root -DryRun
    Assert-Check ($edited.Conflicts -contains 'AGENTS.md') 'Edited managed block was silently accepted'
    $mixed = [IO.Directory]::CreateDirectory("$root/mixed").FullName
    [IO.File]::WriteAllText("$mixed/AGENTS.md",'Custom project')
    [IO.File]::WriteAllText("$mixed/CLAUDE.md",'Custom client')
    $options = @{Path=$mixed; Resolution=@{'instructions:AGENTS.md'='Merge'; 'instructions:CLAUDE.md'='Preserve'}}
    $plan = & $doctor plan @options
    $result = & $doctor apply @options -ExpectedPlan $plan.PlanHash
    Assert-Check ($result.Readiness -eq 'DEGRADED' -and $result.Conflicts -contains 'CLAUDE.md' -and
        [IO.File]::ReadAllText("$mixed/CLAUDE.md") -ceq 'Custom client' -and
        [IO.File]::ReadAllText("$mixed/AGENTS.md") -match 'EFES:START') 'Component resolution leaked across rules'
    foreach ($client in 'Codex','Claude') {
        $check = & $doctor doctor -Client $client -Path $mixed
        Assert-Check ($check.MetadataEstimate.client -eq $client -and $check.InstalledSkills.Count -eq 2) 'Missing host diagnostics'
    }
    foreach ($profileName in 'Minimal','Standard','Research','Legacy','Product','Advanced','Full') {
        $folder = [IO.Directory]::CreateDirectory((Join-Path $root $profileName)).FullName
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $installed = & $setup -Path $folder -Profile $profileName
        $watch.Stop()
        $guidance = Get-Content "$folder/AGENTS.md" -Raw
        Assert-Check (!$installed.Conflicts -and $guidance -notmatch 'Only use Python') "Profile conflict $profileName"
        foreach ($scriptName in 'Start-Session','Query-CodeMap') {
            if ($guidance -match "$scriptName.ps1") {
                Assert-Check (Get-ChildItem "$folder/.agents/skills" -Recurse -Filter "$scriptName.ps1") "Missing $scriptName"
            }
        }
        $noop = & $setup -Path $folder -DryRun
        Assert-Check (!$noop.FilePlan -and !$noop.Conflicts) "Repeat changed $profileName"
        "$profileName $($installed.FilePlan.Count) files $($watch.ElapsedMilliseconds) ms"
    }
    'PASS portable profiles, approval, preview parity and exclusions'
} finally {
    if ((Split-Path $root -Leaf) -match '^portable-[0-9a-f]{32}$') { Remove-Item -LiteralPath $root -Recurse -Force }
}
