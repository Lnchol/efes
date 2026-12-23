[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$manifest = Join-Path (Split-Path $PSScriptRoot) 'tools/efesmap/Cargo.toml'
& cargo build --locked --release --manifest-path $manifest
if ($LASTEXITCODE) { throw 'efesmap build failed.' }
$name = if ($env:OS -eq 'Windows_NT') { 'efesmap.exe' } else { 'efesmap' }
$dir = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'EFES/bin'
$null = [IO.Directory]::CreateDirectory($dir)
$target = Join-Path $dir $name
$source = Join-Path (Split-Path $manifest) "target/release/$name"
if ((Test-Path -LiteralPath $target) -and (Get-FileHash $target).Hash -eq (Get-FileHash $source).Hash) { return $target }
Copy-Item -LiteralPath $source -Destination $target -Force
$target
