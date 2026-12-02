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

function Protect-EfesRedactedText([string] $Text, [string] $Secret = $null) {
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $clean = $Text
    if (-not [string]::IsNullOrEmpty($Secret)) {
        $clean = $clean.Replace($Secret, '[REDACTED_API_KEY]')
    }
    $clean = [regex]::Replace($clean, 'AIza[0-9A-Za-z_\-]{20,}', '[REDACTED_API_KEY]')
    return $clean
}

function Format-EfesWinArg([string] $Arg) {
    if ($null -eq $Arg -or $Arg.Length -eq 0) { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    '"' + ($Arg -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Invoke-EfesGraphify(
    [string] $Executable,
    [string[]] $Arguments,
    [hashtable] $Environment = $null,
    [string] $GeminiSecret = $null,
    [int] $TimeoutSeconds = 0
) {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $ext = [IO.Path]::GetExtension($Executable)
    $argString = (@($Arguments | ForEach-Object { Format-EfesWinArg $_ }) -join ' ')
    if ($ext -ieq '.cmd' -or $ext -ieq '.bat') {
        $info.FileName = if ($env:ComSpec) { $env:ComSpec } else { 'cmd.exe' }
        $info.Arguments = "/d /c `"`"$Executable`" $argString`""
    } else {
        $info.FileName = $Executable
        $info.Arguments = $argString
    }
    $info.WorkingDirectory = (Get-Location).ProviderPath
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true

    # Strip all third-party cloud provider keys so no silent paid or alternative fallback can occur.
    foreach ($blocked in @('GEMINI_API_KEY', 'GOOGLE_API_KEY', 'OPENAI_API_KEY', 'ANTHROPIC_API_KEY', 'DEEPSEEK_API_KEY', 'MOONSHOT_API_KEY')) {
        if ($info.EnvironmentVariables.ContainsKey($blocked)) { $info.EnvironmentVariables.Remove($blocked) }
    }
    $info.EnvironmentVariables['GRAPHIFY_NO_AUTO_REFRESH'] = '1'
    $info.EnvironmentVariables['GRAPHIFY_QUERY_LOG_DISABLE'] = '1'
    if ($Environment) {
        foreach ($key in $Environment.Keys) {
            if ($null -eq $Environment[$key]) {
                if ($info.EnvironmentVariables.ContainsKey($key)) { $info.EnvironmentVariables.Remove($key) }
            } else {
                $info.EnvironmentVariables[$key] = [string] $Environment[$key]
            }
        }
    }
    if (-not [string]::IsNullOrEmpty($GeminiSecret)) {
        $info.EnvironmentVariables['GEMINI_API_KEY'] = $GeminiSecret
    }

    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $info
    $timedOut = $false
    try {
        $null = $process.Start()
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        if ($TimeoutSeconds -gt 0) {
            $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
            if ($timedOut -and -not $process.HasExited) {
                try { $process.Kill() } catch { }
            }
        } else {
            $process.WaitForExit()
        }
        $null = [Threading.Tasks.Task]::WaitAll(@($stdoutTask, $stderrTask), 5000)
        $outText = if ($stdoutTask.IsCompleted -and -not $stdoutTask.IsFaulted) { $stdoutTask.Result.TrimEnd("`r", "`n") } else { '' }
        $errText = if ($stderrTask.IsCompleted -and -not $stderrTask.IsFaulted) { $stderrTask.Result.TrimEnd("`r", "`n") } else { '' }
        [pscustomobject]@{
            ExitCode = if ($timedOut) { 124 } else { $process.ExitCode }
            Output = (Protect-EfesRedactedText $outText $GeminiSecret)
            Stderr = (Protect-EfesRedactedText $errText $GeminiSecret)
            TimedOut = $timedOut
        }
    } catch {
        [pscustomobject]@{
            ExitCode = 1
            Output = ''
            Stderr = (Protect-EfesRedactedText $_.Exception.Message $GeminiSecret)
            TimedOut = $false
        }
    } finally {
        if ($info.EnvironmentVariables.ContainsKey('GEMINI_API_KEY')) { $info.EnvironmentVariables.Remove('GEMINI_API_KEY') }
        $process.Dispose()
    }
}

function Get-EfesGeminiSecretPath([string] $Override = $null) {
    if (-not [string]::IsNullOrWhiteSpace($Override)) { return $Override }
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [Environment]::GetFolderPath('LocalApplicationData') }
    return (Join-Path $base 'efes/secrets/gemini-api-key.dpapi')
}

function Read-EfesGeminiSecretBytes([string] $SecretPath = $null) {
    $path = Get-EfesGeminiSecretPath $SecretPath
    $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if (-not $item -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
    try {
        Add-Type -AssemblyName System.Security
        $blob = [IO.File]::ReadAllBytes($item.FullName)
        $entropy = [Text.Encoding]::UTF8.GetBytes('efes-graphify-gemini-v1')
        $bytes = [Security.Cryptography.ProtectedData]::Unprotect(
            $blob,
            $entropy,
            [Security.Cryptography.DataProtectionScope]::CurrentUser
        )
        try {
            $value = [Text.Encoding]::UTF8.GetString($bytes)
            if ([string]::IsNullOrWhiteSpace($value)) { return $null }
            return $value
        } finally {
            if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
        }
    } catch { return $null }
}

function Resolve-EfesGeminiCredential([string] $SecretPath = $null, [string] $KeySource = 'Auto') {
    $effective = if ($KeySource -eq 'Auto' -and -not [string]::IsNullOrWhiteSpace($SecretPath)) { 'Dpapi' } else { $KeySource }
    if ($effective -eq 'Auto' -or $effective -eq 'Env') {
        foreach ($scope in @('Process', 'User', 'Machine')) {
            try {
                $target = [Enum]::Parse([EnvironmentVariableTarget], $scope)
                $envVal = [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', $target)
                if (-not [string]::IsNullOrWhiteSpace($envVal)) {
                    return [pscustomobject]@{ Value = $envVal.Trim(); Source = "env:$scope" }
                }
            } catch { continue }
        }
    }
    if ($effective -eq 'Auto' -or $effective -eq 'Dpapi') {
        $dpapiVal = Read-EfesGeminiSecretBytes $SecretPath
        if (-not [string]::IsNullOrWhiteSpace($dpapiVal)) {
            return [pscustomobject]@{ Value = $dpapiVal.Trim(); Source = 'dpapi' }
        }
    }
    return [pscustomobject]@{ Value = $null; Source = 'none' }
}

function Get-EfesGeminiSecretStatus([string] $SecretPath = $null, [string] $KeySource = 'Auto') {
    $cred = Resolve-EfesGeminiCredential $SecretPath $KeySource
    try {
        if ($cred -and -not [string]::IsNullOrEmpty($cred.Value)) {
            $fp = (Get-EfesTextSha256 $cred.Value).Substring(0, 8)
            return [pscustomobject]@{ Configured = $true; Source = $cred.Source; Fingerprint = $fp }
        }
        return [pscustomobject]@{ Configured = $false; Source = 'none'; Fingerprint = $null }
    } finally {
        $cred = $null
    }
}

function Get-EfesProjectGraphifyConsent([string] $ProjectRoot) {
    $default = [pscustomobject]@{
        SemanticConsent = $false
        FreeTierAcknowledged = $false
        Provider = 'gemini'
        Model = $null
        KeySource = 'env-first'
        Allowlist = @()
    }
    $path = Get-EfesLocalFile $ProjectRoot 'docs/memory/project.json'
    if (-not $path) { return $default }
    try {
        $parsed = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($path))
        if (-not $parsed -or -not $parsed.graphify) { return $default }
        $g = $parsed.graphify
        return [pscustomobject]@{
            SemanticConsent = ($g.semanticConsent -eq $true)
            FreeTierAcknowledged = ($g.freeTierAcknowledged -eq $true)
            Provider = if ($g.provider) { [string]$g.provider } else { 'gemini' }
            Model = if ($g.model) { [string]$g.model } else { $null }
            KeySource = if ($g.keySource) { [string]$g.keySource } else { 'env-first' }
            Allowlist = if ($g.allowlist) { @($g.allowlist | ForEach-Object { [string]$_ }) } else { @() }
        }
    } catch { return $default }
}

function Get-EfesDefaultIgnoreLines {
    @(
        '.agents/'
        '.claude/'
        'graphify-out/'
        '.efes-map-*/'
        '.efes-update-*/'
        'docs/efes/'
        'docs/memory/project.json'
        'docs/memory/checkpoints/'
        '.env'
        '.env.*'
        '*secret*'
        '*credential*'
        '*.pem'
        '*.key'
        '*.p12'
        '*.pfx'
        '*.jks'
        '*.kdbx'
        '**/*.local.json'
        '*.m3u'
        '*.m3u8'
        '*.xspf'
        '*.pls'
        '*.db'
        '*.sqlite'
        '*.sqlite3'
        '*.mdb'
        '*.accdb'
        '*.sql'
        '*.dump'
        'userdata/'
        'user-data/'
        'profiles/'
        'playlists/'
        'secrets/'
        'private/'
        'node_modules/'
        'vendor/'
        '.venv/'
        'venv/'
        '__pycache__/'
        'dist/'
        'build/'
        'out/'
        'target/'
        'bin/'
        'obj/'
        'coverage/'
        '.cache/'
        '.tmp/'
    )
}

function Get-EfesGraphifyVersion([string] $Executable) {
    if (-not $Executable) { return $null }
    $result = Invoke-EfesGraphify $Executable @('--version')
    if ($result.ExitCode -eq 0 -and -not [string]::IsNullOrWhiteSpace($result.Output)) {
        return $result.Output.Trim()
    }
    return $null
}

function Get-EfesTextSha256([string] $Text) {
    $utf8 = [Text.UTF8Encoding]::new($false)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $utf8.GetBytes(($Text -replace '\r\n', "`n"))
        [BitConverter]::ToString($algorithm.ComputeHash($bytes)).Replace('-', '')
    } finally { $algorithm.Dispose() }
}

function Get-EfesFileSha256([string] $FullPath) {
    $algorithm = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($FullPath)
    try {
        [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '')
    } finally {
        $stream.Dispose()
        $algorithm.Dispose()
    }
}

function Get-EfesLocalFile([string] $ProjectRoot, [string] $Relative) {
    if ([string]::IsNullOrWhiteSpace($Relative) -or [IO.Path]::IsPathRooted($Relative)) { return $null }
    $pathComparison = if ([IO.Path]::DirectorySeparatorChar -eq '\') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
    $rootPrefix = $ProjectRoot.TrimEnd([char[]] @('\', '/')) + [IO.Path]::DirectorySeparatorChar
    try {
        $fullPath = [IO.Path]::GetFullPath((Join-Path $ProjectRoot $Relative))
        if (-not $fullPath.StartsWith($rootPrefix, $pathComparison) -or -not [IO.File]::Exists($fullPath)) { return $null }
        for ($item = $fullPath; -not $item.Equals($ProjectRoot, $pathComparison); $item = [IO.Path]::GetDirectoryName($item)) {
            if ([IO.File]::GetAttributes($item) -band [IO.FileAttributes]::ReparsePoint) { return $null }
        }
        return $fullPath
    } catch { return $null }
}

function Get-EfesIgnorePatterns([string] $ProjectRoot) {
    $path = Get-EfesLocalFile $ProjectRoot '.graphifyignore'
    if (-not $path) { return @() }
    $lines = [IO.File]::ReadAllText($path) -split '\r?\n'
    $patterns = [System.Collections.Generic.List[string]]::new()
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#') -or $trimmed.StartsWith('!')) { continue }
        $patterns.Add($trimmed)
    }
    return $patterns.ToArray()
}

function Test-EfesExcludedPath([string] $Relative, [string[]] $IgnorePatterns = @()) {
    if ([string]::IsNullOrWhiteSpace($Relative)) { return $true }
    $norm = $Relative.Replace('\', '/') -replace '^(?:\./)+', ''
    $parts = $norm -split '/'
    $leaf = $parts[-1]

    # Mandatory secret, sensitive-data, IPTV, DB, and generated-file exclusions (always enforced).
    $blockedDirs = @(
        '.git', '.agents', '.claude', 'graphify-out', 'node_modules', 'vendor',
        '.venv', 'venv', '__pycache__', 'dist', 'build', 'out', 'target', 'bin', 'obj',
        'coverage', '.cache', '.tmp', 'userdata', 'user-data', 'profiles', 'playlists', 'secrets', 'private'
    )
    for ($i = 0; $i -lt ($parts.Length - 1); $i++) {
        $seg = $parts[$i]
        if ($blockedDirs -contains $seg -or $seg -like '.efes-map-*' -or $seg -like '.efes-update-*') { return $true }
    }
    if ($norm -like 'docs/memory/checkpoints/*' -or $norm -eq 'docs/memory/checkpoints' -or
        $norm -like 'docs/efes/*' -or $norm -eq 'docs/efes' -or $norm -ieq 'docs/memory/project.json') { return $true }
    if ($leaf -ieq '.gitignore' -or $leaf -ieq '.graphifyignore') { return $true }
    if (($leaf -ieq '.env' -or ($leaf -ilike '.env.*' -and $leaf -ine '.env.example')) -or
        $leaf -ilike '*.pem' -or $leaf -ilike '*.key' -or $leaf -ilike '*.p12' -or $leaf -ilike '*.pfx' -or
        $leaf -ilike '*.jks' -or $leaf -ilike '*.kdbx' -or $leaf -ilike '*.local.json' -or
        $leaf -ilike '*.m3u' -or $leaf -ilike '*.m3u8' -or $leaf -ilike '*.xspf' -or $leaf -ilike '*.pls' -or
        $leaf -ilike '*.db' -or $leaf -ilike '*.sqlite' -or $leaf -ilike '*.sqlite3' -or $leaf -ilike '*.mdb' -or
        $leaf -ilike '*.accdb' -or $leaf -ilike '*.sql' -or $leaf -ilike '*.dump') {
        return $true
    }

    foreach ($pattern in $IgnorePatterns) {
        $p = $pattern.Replace('\', '/').TrimStart('/')
        if (-not $p) { continue }
        if ($p.EndsWith('/')) {
            $dir = $p.TrimEnd('/')
            if ($dir.Contains('*')) {
                foreach ($seg in $parts[0..([Math]::Max(0, $parts.Length - 2))]) {
                    if ($seg -ilike $dir) { return $true }
                }
            } elseif ($norm -ilike "$dir/*" -or $norm -ieq $dir -or $norm -ilike "*/$dir/*") {
                return $true
            }
        } elseif ($p.StartsWith('**/')) {
            $sub = $p.Substring(3)
            if ($norm -ilike $sub -or $norm -ilike "*/$sub" -or $leaf -ilike $sub) { return $true }
        } elseif ($p.Contains('/')) {
            if ($norm -ilike $p) { return $true }
        } else {
            if ($leaf -ilike $p -or $norm -ilike $p) { return $true }
        }
    }
    return $false
}

function Test-EfesSemanticSafety([string] $ProjectRoot, [string[]] $Allowlist = @()) {
    $ignorePatterns = Get-EfesIgnorePatterns $ProjectRoot
    $candidates = [System.Collections.Generic.List[string]]::new()
    $stack = [System.Collections.Generic.Stack[string]]::new()
    $stack.Push($ProjectRoot)
    $rootPrefixLen = $ProjectRoot.TrimEnd([char[]] @('\', '/')).Length + 1
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        foreach ($child in Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue) {
            if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            $rel = $child.FullName.Substring($rootPrefixLen).Replace('\', '/')
            if ($child.PSIsContainer) {
                if (-not (Test-EfesExcludedPath "$rel/placeholder" $ignorePatterns)) { $stack.Push($child.FullName) }
            } else {
                if (Test-EfesExcludedPath $rel $ignorePatterns) { continue }
                if ($Allowlist -and $Allowlist.Count -gt 0) {
                    $matched = $false
                    foreach ($allow in $Allowlist) {
                        $a = $allow.Replace('\', '/').TrimStart('/')
                        if ($a.EndsWith('/') -and $rel -ilike "$a*") { $matched = $true; break }
                        elseif ($rel -ilike $a) { $matched = $true; break }
                    }
                    if (-not $matched) { continue }
                }
                $candidates.Add($rel)
            }
        }
    }

    $secretRegex = '(?i)(?:AIza[0-9A-Za-z_\-]{20,}|sk-[A-Za-z0-9_\-]{20,}|ghp_[A-Za-z0-9]{20,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|https?://[^/\s:@]+:[^/\s@]+@|(?:username|user)=[^&\s]+&(?:password|pass)=[^&\s]+|Authorization\s*:\s*Bearer\s+\S{12,})'
    $blocked = [System.Collections.Generic.List[string]]::new()
    $scanned = 0
    foreach ($rel in ($candidates | Sort-Object)) {
        $full = Get-EfesLocalFile $ProjectRoot $rel
        if (-not $full) { continue }
        $info = [IO.FileInfo]::new($full)
        if ($info.Length -gt 524288) { continue }
        $scanned++
        try {
            $text = [IO.File]::ReadAllText($full)
            if ($text -match $secretRegex) {
                $blocked.Add($rel)
            }
        } catch { continue }
    }
    [pscustomobject]@{
        Safe = ($blocked.Count -eq 0)
        BlockedFiles = $blocked.ToArray()
        ScannedCount = $scanned
        Reason = if ($blocked.Count -gt 0) { "Pre-transmission secret/credential screen blocked $($blocked.Count) file(s)." } else { $null }
    }
}

function Get-EfesIndexConfigHash([string] $ProjectRoot) {
    $parts = [System.Collections.Generic.List[string]]::new()
    $parts.Add('wrapperVersion=1')
    $parts.Add('defaults=' + ((Get-EfesDefaultIgnoreLines) -join '|'))
    foreach ($name in '.graphifyignore', '.gitignore') {
        $file = Get-EfesLocalFile $ProjectRoot $name
        if ($file) {
            $parts.Add("$name=" + ([IO.File]::ReadAllText($file) -replace '\r\n', "`n"))
        } else {
            $parts.Add("$name=<absent>")
        }
    }
    Get-EfesTextSha256 ($parts -join "`n---`n")
}

function Get-EfesIndexSnapshot([string] $ProjectRoot, $PreviousFiles = $null) {
    $ignorePatterns = Get-EfesIgnorePatterns $ProjectRoot
    $prevMap = @{}
    if ($PreviousFiles -is [pscustomobject]) {
        foreach ($prop in $PreviousFiles.PSObject.Properties) { $prevMap[$prop.Name] = $prop.Value }
    } elseif ($PreviousFiles -is [hashtable] -or $PreviousFiles -is [Collections.Specialized.OrderedDictionary]) {
        foreach ($key in $PreviousFiles.Keys) { $prevMap[$key] = $PreviousFiles[$key] }
    }

    $candidates = [System.Collections.Generic.List[string]]::new()
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $usedGit = $false
    if ($git) {
        $ErrorActionPreference = 'SilentlyContinue'
        $PSNativeCommandUseErrorActionPreference = $false
        $inWorktree = (& $git.Source -C $ProjectRoot rev-parse --is-inside-work-tree 2>$null) -eq 'true'
        if ($inWorktree) {
            $listed = @(& $git.Source -C $ProjectRoot -c core.quotepath=false ls-files --cached --others --exclude-standard -- . 2>$null)
            if ($LASTEXITCODE -eq 0) {
                $usedGit = $true
                foreach ($rel in $listed) {
                    if ([string]::IsNullOrWhiteSpace($rel)) { continue }
                    $candidates.Add($rel.Replace('\', '/'))
                }
            }
        }
    }
    if (-not $usedGit) {
        $stack = [System.Collections.Generic.Stack[string]]::new()
        $stack.Push($ProjectRoot)
        $rootPrefixLen = $ProjectRoot.TrimEnd([char[]] @('\', '/')).Length + 1
        while ($stack.Count -gt 0) {
            $dir = $stack.Pop()
            foreach ($child in Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue) {
                if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                $rel = $child.FullName.Substring($rootPrefixLen).Replace('\', '/')
                if ($child.PSIsContainer) {
                    if (-not (Test-EfesExcludedPath "$rel/placeholder" $ignorePatterns)) {
                        $stack.Push($child.FullName)
                    }
                } else {
                    $candidates.Add($rel)
                }
            }
        }
    }

    $snapshot = [ordered]@{}
    foreach ($rel in ($candidates | Sort-Object -Unique)) {
        if ([IO.Path]::GetExtension($rel) -ieq '.md') { continue }
        if (Test-EfesExcludedPath $rel $ignorePatterns) { continue }
        $fullPath = Get-EfesLocalFile $ProjectRoot $rel
        if (-not $fullPath) { continue }
        $info = [IO.FileInfo]::new($fullPath)
        $len = [long] $info.Length
        $ticks = [long] $info.LastWriteTimeUtc.Ticks
        $prev = $prevMap[$rel]
        if ($prev -and [long]$prev.length -eq $len -and [long]$prev.mtimeUtcTicks -eq $ticks -and -not [string]::IsNullOrWhiteSpace([string]$prev.sha256)) {
            $hash = [string] $prev.sha256
        } else {
            $hash = Get-EfesFileSha256 $fullPath
        }
        $snapshot[$rel] = [pscustomobject]@{ sha256 = $hash; length = $len; mtimeUtcTicks = $ticks }
    }
    return $snapshot
}

function Compare-EfesIndexSnapshots($PreviousFiles, $CurrentFiles) {
    $prevMap = @{}
    if ($PreviousFiles -is [pscustomobject]) {
        foreach ($prop in $PreviousFiles.PSObject.Properties) { $prevMap[$prop.Name] = $prop.Value }
    } elseif ($PreviousFiles -is [hashtable] -or $PreviousFiles -is [Collections.Specialized.OrderedDictionary]) {
        foreach ($key in $PreviousFiles.Keys) { $prevMap[$key] = $PreviousFiles[$key] }
    }
    $currMap = @{}
    if ($CurrentFiles -is [pscustomobject]) {
        foreach ($prop in $CurrentFiles.PSObject.Properties) { $currMap[$prop.Name] = $prop.Value }
    } elseif ($CurrentFiles -is [hashtable] -or $CurrentFiles -is [Collections.Specialized.OrderedDictionary]) {
        foreach ($key in $CurrentFiles.Keys) { $currMap[$key] = $CurrentFiles[$key] }
    }

    $rawAdded = [System.Collections.Generic.List[string]]::new()
    $modified = [System.Collections.Generic.List[string]]::new()
    $unchanged = [System.Collections.Generic.List[string]]::new()
    $rawDeleted = [System.Collections.Generic.List[string]]::new()

    foreach ($path in ($currMap.Keys | Sort-Object)) {
        if (-not $prevMap.ContainsKey($path)) {
            $rawAdded.Add($path)
        } elseif ($prevMap[$path].sha256 -ceq $currMap[$path].sha256) {
            $unchanged.Add($path)
        } else {
            $modified.Add($path)
        }
    }
    foreach ($path in ($prevMap.Keys | Sort-Object)) {
        if (-not $currMap.ContainsKey($path)) { $rawDeleted.Add($path) }
    }

    # Pair deleted + added paths with identical content hashes as renames.
    $addedByHash = @{}
    foreach ($path in $rawAdded) {
        $h = $currMap[$path].sha256
        if (-not $addedByHash.ContainsKey($h)) { $addedByHash[$h] = [System.Collections.Generic.Queue[string]]::new() }
        $addedByHash[$h].Enqueue($path)
    }
    $renamed = [System.Collections.Generic.List[object]]::new()
    $deleted = [System.Collections.Generic.List[string]]::new()
    $matchedAdded = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($oldPath in $rawDeleted) {
        $h = $prevMap[$oldPath].sha256
        if ($addedByHash.ContainsKey($h) -and $addedByHash[$h].Count -gt 0) {
            $newPath = $addedByHash[$h].Dequeue()
            $null = $matchedAdded.Add($newPath)
            $renamed.Add([pscustomobject]@{ from = $oldPath; to = $newPath; sha256 = $h })
        } else {
            $deleted.Add($oldPath)
        }
    }
    $added = @($rawAdded | Where-Object { -not $matchedAdded.Contains($_) })

    [pscustomobject]@{
        Added = $added
        Modified = $modified.ToArray()
        Deleted = $deleted.ToArray()
        Renamed = $renamed.ToArray()
        Unchanged = $unchanged.ToArray()
    }
}

function Read-EfesIndexState([string] $MapDir) {
    $statePath = Join-Path $MapDir 'efes-index-state.json'
    $item = Get-Item -LiteralPath $statePath -Force -ErrorAction SilentlyContinue
    if (-not $item -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
    try {
        $parsed = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($item.FullName))
        if ($parsed -is [pscustomobject] -and $parsed.schemaVersion -eq 1) { return $parsed }
    } catch { return $null }
    return $null
}

function Write-EfesIndexState(
    [string] $MapDir,
    [string] $IndexerVersion,
    [string] $ConfigHash,
    $Files,
    [string] $SemanticHash = $null,
    [string] $SemanticBackend = $null
) {
    $state = [ordered]@{
        schemaVersion = 1
        wrapperVersion = 1
        indexer = 'graphify'
        indexerVersion = $IndexerVersion
        configHash = $ConfigHash
        semanticHash = $SemanticHash
        semanticBackend = $SemanticBackend
        updatedUtc = [DateTime]::UtcNow.ToString('o')
        files = $Files
    }
    $utf8 = [Text.UTF8Encoding]::new($false)
    $statePath = Join-Path $MapDir 'efes-index-state.json'
    [IO.File]::WriteAllText($statePath, ($state | ConvertTo-Json -Depth 6) + "`n", $utf8)
}

function Remove-EfesRegularDir([string] $DirPath) {
    $item = Get-Item -LiteralPath $DirPath -Force -ErrorAction SilentlyContinue
    if (-not $item -or -not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
    Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction SilentlyContinue
}

function Repair-EfesInterruptedMapSwap([string] $ProjectRoot) {
    $recovered = $false
    foreach ($stage in Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter '.efes-map-stage-*' -Force -ErrorAction SilentlyContinue) {
        Remove-EfesRegularDir $stage.FullName
    }
    $liveDir = Join-Path $ProjectRoot 'graphify-out'
    $liveValid = $null -ne (Get-EfesMapFiles $liveDir $ProjectRoot)
    $backups = @(Get-ChildItem -LiteralPath $ProjectRoot -Directory -Filter '.efes-map-backup-*' -Force -ErrorAction SilentlyContinue |
        Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
        Sort-Object LastWriteTimeUtc -Descending)
    foreach ($backup in $backups) {
        if (-not $liveValid -and $null -ne (Get-EfesMapFiles $backup.FullName $ProjectRoot)) {
            if (Test-Path -LiteralPath $liveDir) { Remove-EfesRegularDir $liveDir }
            if (-not (Test-Path -LiteralPath $liveDir)) {
                [IO.Directory]::Move($backup.FullName, $liveDir)
                $liveValid = $true
                $recovered = $true
                continue
            }
        }
        Remove-EfesRegularDir $backup.FullName
    }
    [pscustomobject]@{ Recovered = $recovered }
}
