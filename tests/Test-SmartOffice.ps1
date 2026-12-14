param([Parameter(Mandatory)] [string] $Project)
$ErrorActionPreference = 'Stop'
$folder = Join-Path $Project '.agents/skills/smart-routing'
$table = Join-Path $folder 'office-routes.json'
$policy = Get-Content -LiteralPath $table -Raw | ConvertFrom-Json
foreach ($file in 'SKILL.md', 'office-routes.json') {
    $other = Join-Path $Project ".claude/skills/smart-routing/$file"
    if ((Get-FileHash $other).Hash -ne (Get-FileHash (Join-Path $folder $file)).Hash) { throw "Native layouts differ: $file" }
}
$text = [IO.File]::ReadAllText((Join-Path $folder 'SKILL.md'))
foreach ($term in 'office-routes.json','BLOCKED','UNVERIFIED','low effort','timestamp','severity','force push','unrelated','authorized handoff') {
    if (-not $text.Contains($term)) { throw "Missing Office guidance: $term" }
}
if ($text -match 'at least high reasoning for every worker|Keep small, coupled') { throw 'Obsolete routing default.' }

# Interpret the installed decision table with synthetic host facts. No host or Git calls.
function Test-Stage($Name, $Facts, $Expected, $Kinds = @()) {
    $stage = $policy.stages | Where-Object name -eq $Name
    if (-not $stage) { throw "Unknown stage $Name" }
    $checks = $policy.workerChecks + $stage.requires
    foreach ($kind in $Kinds) { $checks += $policy.intakeChecks.$kind }
    $actual = $stage.tier
    if (@($stage.when | Where-Object { $_ -notin $Facts }).Count) { $actual = 'skip' }
    elseif (@($checks | Where-Object { $_ -notin $Facts }).Count) { $actual = 'deny' }
    if ($actual -ne $Expected) { throw "$Name expected $Expected got $actual for $Kinds" }
}
$hostFacts = @('dispatchable','sameProvider','accessVerified','contextFits','modelConfirmed','effortConfirmed','slotAvailable')
$read = $hostFacts + @('readOnly','inputSupported','samplePassed')
Test-Stage Intake $read cheapest-fast
foreach ($missing in $read) { Test-Stage Intake ($read -ne $missing) deny }
Test-Stage Intake ($read + 'highOrHigher') deny astraOrSolDocument
Test-Stage Intake ($read + 'terraConfirmed') deny astraOrSolDocument
Test-Stage Intake ($read + 'terraConfirmed' + 'highOrHigher') cheapest-fast astraOrSolDocument
Test-Stage Intake ($read + 'highOrHigher') deny complexDocument
Test-Stage Intake ($read + 'deepReadVerified') deny complexDocument
Test-Stage Intake ($read + 'highOrHigher' + 'deepReadVerified') cheapest-fast complexDocument
Test-Stage Intake ($read + 'timestampsVerified') deny video
Test-Stage Intake ($read + 'requestedTracksVerified') deny video
Test-Stage Intake ($read + 'requestedTracksVerified' + 'timestampsVerified') cheapest-fast video
Test-Stage Assembly $hostFacts skip
$build = $hostFacts + @('outputsToCombine','contractFrozen','exclusivePaths','baselineCaptured')
Test-Stage Assembly $build Sol
foreach ($missing in 'contractFrozen','exclusivePaths','baselineCaptured') { Test-Stage Assembly ($build -ne $missing) deny }
Test-Stage QA $read skip
$qa = $read + @('runChanges','baselineCaptured','isolatedDiff')
Test-Stage QA $qa Astra
foreach ($missing in 'readOnly','baselineCaptured','isolatedDiff') { Test-Stage QA ($qa -ne $missing) deny }
$hunks = [ordered]@{'a:1'='preExisting'; 'a:8'='changedThisRun'; 'b:1'='createdThisRun'; 'other:2'='unrelated'}
$scope = @($hunks.Keys | Where-Object { $hunks[$_] -in $policy.reviewScope })
if (($scope -join ',') -cne 'a:8,b:1') { throw 'Review must isolate this run, even in a dirty file.' }
Test-Stage 'Desk Ops' $hostFacts skip
Test-Stage 'Desk Ops' ($hostFacts + 'housekeepingRequested') deny
Test-Stage 'Desk Ops' ($hostFacts + 'housekeepingRequested' + 'scopedPermissions') cheapest-fast
$approved = @('pushRequested','exactActionAuthorized','leadVerifiedTests','leadVerifiedDiff','leadVerifiedRemote','leadVerifiedBranch','unchangedSinceApproval','normalPush','delegatedPermission')
if (@($policy.pushChecks | Where-Object { $_ -notin $approved }).Count) { throw 'Complete synthetic approval should pass the plan gate.' }
foreach ($missing in $approved) {
    $facts = $approved -ne $missing
    if (-not @($policy.pushChecks | Where-Object { $_ -notin $facts }).Count) { throw "Unsafe push plan without $missing" }
}
Write-Output 'PASS Smart Office policy scenarios (synthetic, no dispatch or push)'
