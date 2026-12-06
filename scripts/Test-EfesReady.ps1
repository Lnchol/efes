[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Path,
    [Parameter(Mandatory)][string] $ExpectedCommit,
    [ValidateSet('Human', 'Json', 'Object')][string] $Format = 'Human'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'EfesReadiness.ps1')
try {
    $report = Get-EfesReadinessReport -Path $Path -ExpectedCommit $ExpectedCommit -Installer (Join-Path $PSScriptRoot 'Apply-Efes.ps1')
} catch {
    $rows = [Collections.Generic.List[object]]::new()
    $rows.Add((New-EfesCapability 'verification:efes' 'required' 'complete readiness check' '' 'Verifier stopped' 'FAILED' `
        'Check the project root and approved installer, then rerun the verification.'))
    $report = New-EfesReadyReport $rows 'not-run'
}

if ($Format -eq 'Json') { $report | ConvertTo-Json -Depth 6 -Compress }
elseif ($Format -eq 'Object') { $report }
else {
    "EFES $($report.Status) [$($report.EvidenceSource)]"
    foreach ($row in $report.Capabilities) {
        $expected = $row.Expected -replace '(sha256:[A-F0-9]{12})[A-F0-9]{52}', '$1...'
        $observed = $row.Observed -replace '(sha256:[A-F0-9]{12})[A-F0-9]{52}', '$1...'
        "[$($row.Requirement)] $($row.Id) | $($row.Status) | expected $expected | observed $observed | $($row.Probe)"
        if ($row.NextAction) { "  $($row.NextAction)" }
    }
}
exit $report.ExitCode
