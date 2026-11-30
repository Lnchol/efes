function Get-EfesPackageManager {
    foreach ($name in 'uv', 'pipx') {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command }
    }
}

function Get-EfesGraphify {
    $command = Get-Command graphify -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }

    # A newly installed tool may still be off PATH in this shell.
    $ErrorActionPreference = 'SilentlyContinue'
    $PSNativeCommandUseErrorActionPreference = $false
    foreach ($name in 'uv', 'pipx') {
        $manager = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $manager) { continue }
        $arguments = if ($name -eq 'uv') { @('tool', 'dir', '--bin') } else { @('environment', '--value', 'PIPX_BIN_DIR') }
        try { $directories = @(& $manager.Source @arguments 2>$null) } catch { continue }
        if ($LASTEXITCODE -ne 0 -or $directories.Count -ne 1) { continue }
        $directory = $directories[0].Trim()
        if (-not [IO.Path]::IsPathRooted($directory)) { continue }
        foreach ($file in 'graphify.exe', 'graphify') {
            $candidate = Join-Path $directory $file
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        }
    }
}

function Get-EfesMapFiles([string] $Path, [string] $ProjectRoot) {
    $folder = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (-not $folder -or -not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
    $files = @{}
    foreach ($name in 'graph.json', 'manifest.json', '.graphify_root') {
        $item = Get-Item -LiteralPath (Join-Path $folder.FullName $name) -Force -ErrorAction SilentlyContinue
        if (-not $item -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
        $files[$name] = $item
    }
    $comparison = if ([IO.Path]::DirectorySeparatorChar -eq '\') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
    $declared = [IO.File]::ReadAllText($files['.graphify_root'].FullName).Trim()
    if ($declared -ne '.' -and -not $declared.Equals($ProjectRoot, $comparison)) { return }
    $manifest = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($files['manifest.json'].FullName))
    if ($manifest -isnot [pscustomobject]) { return }
    # Markdown in the manifest can change independently of the code graph.
    $entries = @($manifest.PSObject.Properties | Where-Object { [IO.Path]::GetExtension($_.Name) -ne '.md' })
    if ($entries.Count) { [pscustomobject]@{ Graph = $files['graph.json']; Entries = $entries } }
}

function Invoke-EfesGraphify([string] $Executable, [string[]] $Arguments) {
    $previousRefresh = $env:GRAPHIFY_NO_AUTO_REFRESH
    $previousLog = $env:GRAPHIFY_QUERY_LOG_DISABLE
    $env:GRAPHIFY_NO_AUTO_REFRESH = '1'
    $env:GRAPHIFY_QUERY_LOG_DISABLE = '1'
    $ErrorActionPreference = 'SilentlyContinue'
    $PSNativeCommandUseErrorActionPreference = $false
    try {
        $output = & $Executable @Arguments 2>$null
        [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = ($output -join [Environment]::NewLine) }
    } catch {
        [pscustomobject]@{ ExitCode = 1; Output = '' }
    } finally {
        $env:GRAPHIFY_NO_AUTO_REFRESH = $previousRefresh
        $env:GRAPHIFY_QUERY_LOG_DISABLE = $previousLog
    }
}
