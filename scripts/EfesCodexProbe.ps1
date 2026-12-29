function Start-EfesProbeProcess([string] $Executable, [string[]] $Arguments, [string] $Root) {
    $start = [Diagnostics.ProcessStartInfo]::new($Executable)
    $start.Arguments = (@($Arguments | ForEach-Object {
        '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
    }) -join ' ')
    $start.WorkingDirectory = $Root
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
    [Diagnostics.Process]::Start($start)
}

function Stop-EfesProbeProcess($Process) {
    try {
        $Process.StandardInput.Close()
        if (-not $Process.WaitForExit(500)) { $Process.Kill() }
    } catch { } finally { $Process.Dispose() }
}

function Invoke-EfesProbeProcess([string] $Executable, [string[]] $Arguments, [string] $Root) {
    $process = Start-EfesProbeProcess $Executable $Arguments $Root
    try {
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $null = $process.StandardError.ReadToEndAsync()
        $process.StandardInput.Close()
        if (-not $process.WaitForExit(8000) -or -not $stdout.Wait(500)) { throw 'Probe timed out.' }
        [pscustomobject]@{ ExitCode = $process.ExitCode; Text = $stdout.GetAwaiter().GetResult() }
    } finally { Stop-EfesProbeProcess $process }
}

function Test-EfesProbePath([string] $Actual, [string] $Expected) {
    if (-not $Actual -or -not [IO.Path]::IsPathRooted($Actual)) { return $false }
    try { [IO.Path]::GetFullPath($Actual).TrimEnd('\', '/') -ieq [IO.Path]::GetFullPath($Expected).TrimEnd('\', '/') }
    catch { $false }
}

function Invoke-EfesCodexRpc($Process, $Timer, [int] $Id, [string] $Method, $Parameters) {
    $request = @{ id = $Id; method = $Method; params = $Parameters } | ConvertTo-Json -Compress -Depth 5
    $Process.StandardInput.WriteLine($request)
    for ($i = 0; $i -lt 128; $i++) {
        $remaining = 8000 - [int]$Timer.ElapsedMilliseconds
        if ($remaining -le 0) { throw 'Codex metadata probe timed out.' }
        $read = $Process.StandardOutput.ReadLineAsync()
        if (-not $read.Wait($remaining)) { throw 'Codex metadata probe timed out.' }
        $line = $read.GetAwaiter().GetResult()
        if (-not $line -or $line.Length -gt 2097152) { throw 'Invalid Codex metadata response.' }
        $message = ConvertFrom-Json -InputObject $line
        if ($message.id -eq $Id -and ($message.PSObject.Properties['result'] -or $message.PSObject.Properties['error'])) {
            if ($message.PSObject.Properties['error'] -and $null -ne $message.error) {
                throw 'Codex metadata RPC returned an error.'
            }
            return $message.result
        }
    }
    throw 'Codex metadata response was not received.'
}

function Test-EfesCodexRulesPreview([string] $Executable, [string] $Root, [string] $Rules) {
    # Preview is ephemeral. Disable hook execution and connector startup in this child only.
    $preview = Invoke-EfesProbeProcess $Executable @('debug', 'prompt-input', '--disable', 'hooks', '--disable',
        'remote_models', '-c', 'mcp_servers={}', '-c', 'analytics.enabled=false') $Root
    if ($preview.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($preview.Text) -or $preview.Text.Length -gt 4194304) { return $false }
    $expected = ($Rules -replace '\r\n', "`n").Trim()
    foreach ($item in (ConvertFrom-Json -InputObject $preview.Text)) {
        if ($item.type -ne 'message' -or $item.role -ne 'user') { continue }
        foreach ($part in $item.content) {
            $text = $part.text -replace '\r\n', "`n"
            $match = [regex]::Match($text, '(?s)\A# AGENTS\.md instructions for (?<root>[^\n]+)\n\s*<INSTRUCTIONS>\s*(?<rules>.*?)\s*</INSTRUCTIONS>')
            if ($match.Success -and (Test-EfesProbePath $match.Groups['root'].Value $Root) -and
                $match.Groups['rules'].Value.Contains($expected)) { return $true }
        }
    }
    $false
}

function Invoke-EfesCodexProbe([string] $Root, [string] $Rules) {
    $result = [pscustomobject]@{
        EvidenceSource = 'codex-native'; Status = 'BLOCKED'; Version = $null
        AuthRequired = $null; AuthPresent = $false; ActiveRoot = $null; CreatedAt = $null
        RulesLoaded = $false; Discovery = $false; Skills = @()
    }
    $codex = Get-Command codex.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $codex) { return $result }

    $result.Status = 'FAILED'
    $process = $null
    try {
        $version = Invoke-EfesProbeProcess $codex.Source @('--version') $Root
        if ($version.ExitCode -ne 0 -or $version.Text -notmatch '\Acodex-cli ([0-9]+\.[0-9]+\.[0-9]+(?:[-+][0-9A-Za-z.-]+)?)\s*\z') { return $result }
        $result.Version = $Matches[1]
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $process = Start-EfesProbeProcess $codex.Source @('app-server', '--listen', 'stdio://', '-c', 'analytics.enabled=false') $Root
        $null = $process.StandardError.ReadToEndAsync()
        $hello = Invoke-EfesCodexRpc $process $timer 1 'initialize' @{ clientInfo = @{ name = 'efes-readiness'; version = '1' } }
        if ($null -eq $hello) { return $result }
        $process.StandardInput.WriteLine('{"method":"initialized"}')

        $account = Invoke-EfesCodexRpc $process $timer 2 'account/read' @{ refreshToken = $false }
        if ($account.requiresOpenaiAuth -is [bool]) {
            $result.AuthRequired = $account.requiresOpenaiAuth
            $result.AuthPresent = $null -ne $account.account
        }
        $listed = Invoke-EfesCodexRpc $process $timer 3 'skills/list' @{ cwds = @($Root); forceReload = $true }
        $projectList = $listed.data | Where-Object { Test-EfesProbePath $_.cwd $Root } | Select-Object -First 1
        if ($null -ne $projectList -and $projectList.PSObject.Properties['skills']) {
            $result.Discovery = $true
            $result.Skills = @($projectList.skills)
        }
        $activeId = [Guid]::Empty
        if ([Guid]::TryParse($env:CODEX_THREAD_ID, [ref]$activeId) -and $activeId -ne [Guid]::Empty) {
            $thread = Invoke-EfesCodexRpc $process $timer 4 'thread/read' @{ threadId = $activeId.ToString(); includeTurns = $false }
            if ($thread.thread.id -ieq $activeId.ToString() -and $thread.thread.createdAt -match '\A[0-9]{1,12}\z') {
                $result.ActiveRoot = $thread.thread.cwd
                $result.CreatedAt = [long]$thread.thread.createdAt
            }
        }
        $result.Status = 'PASS'
    } catch { } finally { if ($process) { Stop-EfesProbeProcess $process } }

    if ($Rules -and $result.Status -eq 'PASS') {
        try { $result.RulesLoaded = Test-EfesCodexRulesPreview $codex.Source $Root $Rules } catch { }
    }
    $result
}
