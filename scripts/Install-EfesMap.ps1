[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$manifest = Join-Path (Split-Path $PSScriptRoot) 'tools/efesmap/Cargo.toml'
& cargo build --locked --release --manifest-path $manifest
if ($LASTEXITCODE) { throw 'efesmap build failed.' }
$name = if ($env:OS -eq 'Windows_NT') { 'efesmap.exe' } else { 'efesmap' }
$localData = [Environment]::GetFolderPath('LocalApplicationData')
# Windows app containers redirect LocalApplicationData to a session-specific directory.
if ($env:OS -eq 'Windows_NT' -and $localData -match '[\\/]Packages[\\/]sandbox\.\{[^}]+\}[\\/]AC$') {
    $localData = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'AppData/Local'
}
$dir = Join-Path $localData 'EFES/bin'
$null = [IO.Directory]::CreateDirectory($dir)
$target = Join-Path $dir $name
$source = Join-Path (Split-Path $manifest) "target/release/$name"
function Get-EfesBinarySha256([string] $FilePath) {
    $stream = [IO.File]::OpenRead($FilePath)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '')
    } finally {
        $stream.Dispose()
        $algorithm.Dispose()
    }
}
if ((Test-Path -LiteralPath $target -PathType Leaf) -and (Get-EfesBinarySha256 $target) -ceq (Get-EfesBinarySha256 $source)) { return $target }
Copy-Item -LiteralPath $source -Destination $target -Force
$target
