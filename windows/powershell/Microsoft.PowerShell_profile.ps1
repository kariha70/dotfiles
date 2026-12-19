# Managed by dotfiles bootstrap.ps1
# Source of truth: windows/powershell/Microsoft.PowerShell_profile.ps1

# --- XDG Base Directory paths (required for direnv and others on Windows) ---
if (-not $env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME = "$env:USERPROFILE\.config" }
if (-not $env:XDG_DATA_HOME) { $env:XDG_DATA_HOME = "$env:USERPROFILE\.local\share" }
if (-not $env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME = "$env:USERPROFILE\.cache" }
if (-not $env:XDG_STATE_HOME) { $env:XDG_STATE_HOME = "$env:USERPROFILE\.local\state" }

$_ripgrepConfig = "$env:XDG_CONFIG_HOME\ripgreprc"
if (-not $env:RIPGREP_CONFIG_PATH -and [IO.File]::Exists($_ripgrepConfig)) {
    $env:RIPGREP_CONFIG_PATH = $_ripgrepConfig
}

$_cargoBin = "$env:USERPROFILE\.cargo\bin"
if ([IO.Directory]::Exists($_cargoBin) -and ($env:PATH -split ';') -notcontains $_cargoBin) {
    $env:PATH = "$_cargoBin;$env:PATH"
}

function Test-InteractivePwsh {
    param([string[]]$Arguments)

    $noExit = $false
    foreach ($argument in $Arguments) {
        if ($argument -match '\.ps1$') { return $noExit }
        if ($argument -notmatch '^(?:[-\u2013-\u2015]{1,2}|/)(\w+)$') { continue }
        $key = $Matches[1].ToLowerInvariant()
        if ($key -like 'noni*') { return $false }
        if ($key -like 'noe*') { $noExit = $true }

        # pwsh accepts prefixes down to -c, -e and -f. Stop before the command's own arguments.
        if ('command'.StartsWith($key) -or 'encodedcommand'.StartsWith($key) -or
            'file'.StartsWith($key) -or $key -in 'ec', 'cwa', 'commandwithargs') {
            return $noExit
        }
    }
    return $true
}

# The VS Code PowerShell host redirects its streams even in the interactive console.
# A child pwsh launched from that console is a separate ConsoleHost.
$_localProfile = "$env:XDG_CONFIG_HOME\powershell\local.ps1"
$canUsePSReadLine = $Host.Name -eq 'Visual Studio Code Host'
if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
    $canUsePSReadLine = Test-InteractivePwsh -Arguments ([Environment]::GetCommandLineArgs())
}
if (-not $canUsePSReadLine -and $env:DOTFILES_POWERSHELL_FULL -ne '1') {
    if ([IO.File]::Exists($_localProfile)) { . $_localProfile }
    return
}

# Walk PATH once per profile load. Each name needs one lookup per directory
# instead of four probes for possible extensions.
function Find-ProfileTool {
    param([string[]]$Names)
    $found = @{}
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in ($env:PATH -split ';')) {
        $dir = $entry.Trim().Trim('"')
        if (-not $dir -or -not $seen.Add($dir) -or -not [IO.Directory]::Exists($dir)) { continue }
        foreach ($name in $Names) {
            if ($found.ContainsKey($name)) { continue }
            try { $files = [IO.Directory]::GetFiles($dir, "$name.*") }
            catch [IO.IOException], [UnauthorizedAccessException] { break }
            if (-not $files.Length) { continue }
            $base = [IO.Path]::Combine($dir, $name)
            foreach ($ext in '.exe', '.cmd', '.bat', '.com') {
                if ($files -contains ($base + $ext)) {
                    $found[$name] = $base + $ext
                    break
                }
            }
        }
        if ($found.Count -eq $Names.Count) { break }
    }
    return $found
}

# --- Shell init caching ---
# Refresh when the binary changes, or weekly if its timestamp is unavailable.
$_shellCacheDir = "$env:LOCALAPPDATA\powershell-cache"
$null = [IO.Directory]::CreateDirectory($_shellCacheDir)

function _Write-ShellCache {
    param([string]$Path, [string]$Text, [Nullable[datetime]]$Timestamp)

    # A same-directory rename publishes only complete files, even on concurrent starts.
    $tmpFile = "$Path.$([IO.Path]::GetRandomFileName()).tmp"
    try {
        [IO.File]::WriteAllText($tmpFile, $Text)
        if ($null -ne $Timestamp) { [IO.File]::SetLastWriteTimeUtc($tmpFile, $Timestamp) }
        [IO.File]::Move($tmpFile, $Path, $true)
    }
    finally {
        [IO.File]::Delete($tmpFile)
    }
}

function _Get-InitScript {
    param([string]$Name, [scriptblock]$Generator)

    $prevOutputEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $output = & $Generator 2>&1
        $errors = [System.Collections.Generic.List[string]]::new()
        $lines = foreach ($entry in $output) {
            if ($entry -is [System.Management.Automation.ErrorRecord]) {
                $errors.Add($entry.ToString())
            }
            elseif ($null -ne $entry) {
                $entry.ToString()
            }
        }
        if ($LASTEXITCODE -ne 0) {
            $detail = ($errors -join " ").Trim()
            if ($detail) {
                Write-Warning "Skipping init for '$Name' (exit $LASTEXITCODE): $detail"
            }
            else {
                Write-Warning "Skipping init for '$Name' (exit $LASTEXITCODE)."
            }
            return $null
        }

        $scriptText = ($lines -join [Environment]::NewLine).Trim()
        if ([string]::IsNullOrWhiteSpace($scriptText)) {
            return $null
        }

        return $scriptText
    }
    catch {
        Write-Warning "Skipping init for '$Name': $($_.Exception.Message)"
        return $null
    }
    finally {
        [Console]::OutputEncoding = $prevOutputEncoding
    }
}

function _Get-CachedInit {
    param(
        [string]$Name,
        [scriptblock]$Generator,
        [string]$BinaryPath
    )
    $cacheFile = "$_shellCacheDir\$Name.ps1"
    $binMtime = if ($BinaryPath) { [IO.File]::GetLastWriteTimeUtc($BinaryPath) }

    # GetLastWriteTimeUtc returns the file time epoch for a missing file.
    $cacheMtime = [IO.File]::GetLastWriteTimeUtc($cacheFile)
    $needsRefresh = if ($null -ne $binMtime) {
        $cacheMtime -ne $binMtime
    }
    else {
        $cacheMtime -lt [datetime]::UtcNow.AddDays(-7)
    }

    if ($needsRefresh) {
        $initScript = _Get-InitScript -Name $Name -Generator $Generator
        if (-not [string]::IsNullOrWhiteSpace($initScript)) {
            try {
                _Write-ShellCache -Path $cacheFile -Text $initScript -Timestamp $binMtime
            }
            catch {
                # Windows can deny replacement while another shell reads the winning file.
                if ([IO.File]::GetLastWriteTimeUtc($cacheFile) -eq $cacheMtime) {
                    Write-Warning "Skipping cache update for '$Name': $($_.Exception.Message)"
                }
            }
        }
    }

    if ([IO.File]::Exists($cacheFile)) { return $cacheFile }
}

function Update-ShellCache {
    Remove-Item (Join-Path -Path $_shellCacheDir -ChildPath "*.ps1") -Force -ErrorAction Ignore
    Write-Host "Shell init cache cleared. Restart your shell to regenerate." -ForegroundColor Yellow
}

# --- PSReadLine ---
$_shellInits = [ordered]@{}
if ($canUsePSReadLine) {
    Import-Module PSReadLine -ErrorAction Ignore
}
if ($canUsePSReadLine -and (Get-Module -Name PSReadLine)) {
    # Install Atuin before the first command, even if the shell never goes idle.
    $_shellInits['atuin'] = { & $_binary init powershell }
    try {
        Set-PSReadLineKeyHandler -Key 'Ctrl+t' -BriefDescription 'Find files' -ScriptBlock {
            try {
                # PSFzf's positional arguments are provider, history, location and history args.
                # Empty chords leave Atuin's Ctrl+R and the other shortcuts alone.
                Import-Module PSFzf -Global -ArgumentList 'Ctrl+t', '', '', '' -ErrorAction Stop
                Invoke-FzfPsReadlineHandlerProvider
            }
            catch {
                Write-Warning "Cannot open the PSFzf file picker: $($_.Exception.Message)"
            }
        }
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        # Atuin owns UpArrow and Ctrl+R for history search -- don't compete.
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
        Set-PSReadLineKeyHandler -Key "Ctrl+f" -Function ForwardWord
        if (-not [Console]::IsOutputRedirected) {
            Set-PSReadLineOption -PredictionSource HistoryAndPlugin
            Set-PSReadLineOption -PredictionViewStyle InlineView
        }
    }
    catch {
        Write-Verbose "Skipping PSReadLine customization: $($_.Exception.Message)"
    }
}

if ($canUsePSReadLine -and $env:DOTFILES_TERMINAL_ICONS -eq '1') {
    Import-Module Terminal-Icons -ErrorAction Ignore
}

# --- Shell inits ---
$_shellInits['zoxide'] = { & $_binary init powershell }
$_shellInits['direnv'] = { & $_binary hook pwsh }
if ($canUsePSReadLine) {
    $_shellInits['starship'] = { & $_binary init powershell --print-full-init }

    # Derive the fast prompt from the linked config. Respect a custom STARSHIP_CONFIG.
    $_fastConfig = "$_shellCacheDir\starship-fast.toml"
    if ($env:STARSHIP_CONFIG -eq $_fastConfig) { $env:STARSHIP_CONFIG = $null }
    if ($env:DOTFILES_STARSHIP_FAST -eq '1' -and -not $env:STARSHIP_CONFIG) {
        $_config = "$env:XDG_CONFIG_HOME\starship.toml"
        if ([IO.File]::Exists($_config)) {
            try {
                $_fastText = [IO.File]::ReadAllText($_config) -replace '(?m)^\$git_status\\\r?\n', ''
                if (-not [IO.File]::Exists($_fastConfig) -or [IO.File]::ReadAllText($_fastConfig) -cne $_fastText) {
                    _Write-ShellCache -Path $_fastConfig -Text $_fastText
                }
                $env:STARSHIP_CONFIG = $_fastConfig
            }
            catch {
                Write-Warning "Skipping fast Starship prompt: $($_.Exception.Message)"
            }
        }
    }
}

$_tools = Find-ProfileTool -Names (@($_shellInits.Keys) + @('eza', 'bat', 'code-insiders'))
foreach ($_tool in $_shellInits.Keys) {
    $_binary = $_tools[$_tool]
    if (-not $_binary) { continue }

    # Dot-source at profile scope so functions and module exports outlive startup.
    $_previousErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Stop'
        if ($_tool -eq 'atuin' -and $null -ne $env:ATUIN_NOBIND) {
            $_init = _Get-InitScript -Name $_tool -Generator $_shellInits[$_tool]
            if ($_init) { . ([scriptblock]::Create($_init)) }
        }
        else {
            $_cacheName = if ($_tool -eq 'starship') { 'starship-full' } else { $_tool }
            $_init = _Get-CachedInit -Name $_cacheName -BinaryPath $_binary -Generator $_shellInits[$_tool]
            if ($_init) { . $_init }
        }
    }
    catch {
        Write-Warning "Skipping init for '$_tool': $($_.Exception.Message)"
    }
    finally {
        $ErrorActionPreference = $_previousErrorAction
    }
}

# Starship replaces global:prompt. Keep zoxide tracking without changing Atuin's exit status.
if ($canUsePSReadLine -and $function:__zoxide_hook) {
    function Invoke-Starship-PreCommand {
        $null = __zoxide_hook
    }
}

if ($_tools['eza']) {
    Set-Alias -Name ls -Value eza -Option AllScope -Force

    function ll {
        eza -al --icons --git @Args
    }

    function la {
        eza -a --icons @Args
    }

    function lt {
        eza --tree --level=2 --icons @Args
    }
}

if ($_tools['bat']) {
    Set-Alias -Name cat -Value bat -Option AllScope -Force
}

function vim { nvim @Args }
function v { nvim @Args }

# PowerShell resolves its read-only aliases before functions with the same names.
Remove-Alias -Name gc, gcm, gl, gp -Scope Global -Force -ErrorAction Ignore
function g { git @Args }
function gs { git status @Args }
function ga { git add @Args }
function gc { git commit @Args }
function gcm { git commit -m @Args }
function gd { git diff @Args }
function gco { git checkout @Args }
function gb { git branch @Args }
function gl { git log --oneline --graph --decorate @Args }
function gp { git pull @Args }

function lg { lazygit @Args }

if ($_tools['code-insiders']) {
    function code-p {
        code-insiders --user-data-dir (Join-Path -Path $HOME -ChildPath ".code-data\kariha70") @Args
    }

    function code-w {
        code-insiders --user-data-dir (Join-Path -Path $HOME -ChildPath ".code-data\michag") @Args
    }
}

function y {
    $tmp = Join-Path -Path $env:TEMP -ChildPath ("yazi-cwd-" + [System.Guid]::NewGuid().ToString() + ".txt")
    yazi @Args --cwd-file="$tmp"
    if (Test-Path -LiteralPath $tmp) {
        $cwd = (Get-Content -LiteralPath $tmp -Raw).Trim()
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        if (-not [string]::IsNullOrWhiteSpace($cwd) -and (Test-Path -LiteralPath $cwd -PathType Container)) {
            Set-Location -LiteralPath $cwd
        }
    }
}

function k { kubectl @Args }

function .. { Set-Location .. }
function ... { Set-Location ../.. }

# Highlight interactive SSH sessions with a temporary terminal tint via
# xterm OSC 10/11/12 and reset via OSC 110/111/112 in finally.
function ssh {
    $sshApp = Get-Command -Name ssh -CommandType Application -ErrorAction Stop | Select-Object -First 1
    if ($MyInvocation.ExpectingInput) {
        $input | & $sshApp.Source @Args
        return
    }

    $applyTheme = $canUsePSReadLine -and ($env:SSH_THEME_ENABLED -ne "0")
    if ($applyTheme) {
        foreach ($arg in $Args) {
            if ($arg -ceq "--") { break }
            if ($arg -ceq "-V" -or $arg -ceq "-G" -or $arg -ceq "-O" -or $arg -clike "-O*") {
                $applyTheme = $false
                break
            }
        }
    }

    if (-not $applyTheme) {
        & $sshApp.Source @Args
        return
    }

    $hexPattern = '^#[0-9A-Fa-f]{6}$'
    $fg = if ($env:SSH_THEME_FOREGROUND -match $hexPattern) { $env:SSH_THEME_FOREGROUND } else { '#f8e7e7' }
    $bg = if ($env:SSH_THEME_BACKGROUND -match $hexPattern) { $env:SSH_THEME_BACKGROUND } else { '#2b161b' }
    $cur = if ($env:SSH_THEME_CURSOR -match $hexPattern) { $env:SSH_THEME_CURSOR } else { '#ff6b6b' }
    $esc = [char]27

    [Console]::Write("${esc}]10;${fg}${esc}\${esc}]11;${bg}${esc}\${esc}]12;${cur}${esc}\")
    try {
        & $sshApp.Source @Args
    }
    finally {
        [Console]::Write("${esc}]110${esc}\${esc}]111${esc}\${esc}]112${esc}\")
    }
}

# Machine-specific untracked overrides (tokens, work aliases, env vars).
if ([IO.File]::Exists($_localProfile)) { . $_localProfile }
