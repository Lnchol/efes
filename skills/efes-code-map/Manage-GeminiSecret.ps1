[CmdletBinding()]
param(
    [ValidateSet('Status', 'Set', 'Rotate', 'Revoke')][string] $Action = 'Status',
    [Security.SecureString] $SecureKey,
    [string] $SecretPath,
    [switch] $Json
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
. (Join-Path $PSScriptRoot 'GraphifyCli.ps1')

$targetPath = Get-EfesGeminiSecretPath $SecretPath

function Emit-SecretResult($Obj) {
    if ($Json) {
        Write-Output ($Obj | ConvertTo-Json -Depth 4 -Compress)
    } else {
        Write-Output $Obj
    }
}

if ($Action -eq 'Status') {
    $status = Get-EfesGeminiSecretStatus $targetPath
    Emit-SecretResult ([pscustomobject]@{
        Action = 'Status'
        Configured = $status.Configured
        Fingerprint = $status.Fingerprint
        Store = 'Windows-DPAPI-CurrentUser'
    })
    exit 0
}

if ($Action -eq 'Revoke') {
    if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
        [IO.File]::Delete($targetPath)
    }
    Emit-SecretResult ([pscustomobject]@{
        Action = 'Revoke'
        Configured = $false
        Fingerprint = $null
        Store = 'Windows-DPAPI-CurrentUser'
    })
    exit 0
}

# Set or Rotate
if (-not $SecureKey) {
    $SecureKey = Read-Host -Prompt 'Enter Gemini API key (input hidden)' -AsSecureString
}
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureKey)
$plain = $null
$plainBytes = $null
try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    if ([string]::IsNullOrWhiteSpace($plain) -or $plain -match '\s') {
        throw 'Gemini API key must be non-empty and contain no whitespace.'
    }
    $plainBytes = [Text.Encoding]::UTF8.GetBytes($plain)
    $entropy = [Text.Encoding]::UTF8.GetBytes('efes-graphify-gemini-v1')
    $protected = [Security.Cryptography.ProtectedData]::Protect(
        $plainBytes,
        $entropy,
        [Security.Cryptography.DataProtectionScope]::CurrentUser
    )
    $fingerprint = (Get-EfesTextSha256 $plain).Substring(0, 8)
    $dir = Split-Path -Parent $targetPath
    if (-not (Test-Path -LiteralPath $dir)) { $null = [IO.Directory]::CreateDirectory($dir) }
    $temp = Join-Path $dir ('.efes-key-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllBytes($temp, $protected)
        if (Test-Path -LiteralPath $targetPath -PathType Leaf) {
            [IO.File]::Replace($temp, $targetPath, [NullString]::Value)
        } else {
            [IO.File]::Move($temp, $targetPath)
        }
    } finally {
        if (Test-Path -LiteralPath $temp -PathType Leaf) { [IO.File]::Delete($temp) }
    }
    Emit-SecretResult ([pscustomobject]@{
        Action = $Action
        Configured = $true
        Fingerprint = $fingerprint
        Store = 'Windows-DPAPI-CurrentUser'
    })
} finally {
    if ($bstr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    if ($plainBytes) { [Array]::Clear($plainBytes, 0, $plainBytes.Length) }
    $plain = $null
}
