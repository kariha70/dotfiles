# Managed by dotfiles bootstrap.ps1
# Source of truth: windows/powershell/Microsoft.PowerShell_profile.ps1

# --- XDG Base Directory paths (required for direnv and others on Windows) ---
if (-not $env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME = "$env:USERPROFILE\.config" }
if (-not $env:XDG_DATA_HOME) { $env:XDG_DATA_HOME = "$env:USERPROFILE\.local\share" }
if (-not $env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME = "$env:USERPROFILE\.cache" }
if (-not $env:XDG_STATE_HOME) { $env:XDG_STATE_HOME = "$env:USERPROFILE\.local\state" }

$_ripgrepConfig = Join-Path -Path $env:XDG_CONFIG_HOME -ChildPath "ripgreprc"
if (-not $env:RIPGREP_CONFIG_PATH -and (Test-Path -LiteralPath $_ripgrepConfig)) {
    $env:RIPGREP_CONFIG_PATH = $_ripgrepConfig
}

$_cargoBin = Join-Path -Path $env:USERPROFILE -ChildPath ".cargo\bin"
if (Test-Path -LiteralPath $_cargoBin) {
    $pathEntries = $env:PATH -split ";"
    if (-not ($pathEntries | Where-Object { [System.StringComparer]::OrdinalIgnoreCase.Equals($_, $_cargoBin) })) {
        $env:PATH = "$_cargoBin;$env:PATH"
    }
}

# --- Command existence cache (fast PATH lookup, avoids slow module scans and $Error pollution) ---
$_cmdCache = @{}
$_cmdPathSnapshot = $null
$_cmdPathDirs = $null
$_cmdPathExts = @(".exe", ".cmd", ".bat", ".com")

function Resolve-CmdPath {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return $null
    }

    if ($script:_cmdPathSnapshot -ne $env:PATH) {
        $script:_cmdPathSnapshot = $env:PATH
        $script:_cmdCache.Clear()
        $dirs = [System.Collections.Generic.List[string]]::new()
        $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($entry in ($env:PATH -split ";")) {
            $trimmed = $entry.Trim()
            if (-not [string]::IsNullOrWhiteSpace($trimmed) -and $seen.Add($trimmed) -and [System.IO.Directory]::Exists($trimmed)) {
                $dirs.Add($trimmed)
            }
        }
        $script:_cmdPathDirs = $dirs
    }

    if (-not $script:_cmdCache.ContainsKey($Name)) {
        $resolved = $null
        $hasExt = [System.IO.Path]::HasExtension($Name)
        foreach ($dir in $script:_cmdPathDirs) {
            $base = [System.IO.Path]::Combine($dir, $Name)
            if ($hasExt -and [System.IO.File]::Exists($base)) {
                $resolved = $base
                break
            }
            foreach ($ext in $script:_cmdPathExts) {
                $candidate = $base + $ext
                if ([System.IO.File]::Exists($candidate)) {
                    $resolved = $candidate
                    break
                }
            }
            if ($null -ne $resolved) { break }
        }
        $script:_cmdCache[$Name] = $resolved
    }
    return $script:_cmdCache[$Name]
}

function Test-Cmd {
    param([string]$Name)
    return $null -ne (Resolve-CmdPath -Name $Name)
}

# --- Shell init caching ---
# Cache slower subprocess-generated init scripts to files, regenerate weekly or on demand via Update-ShellCache.
$_shellCacheDir = "$env:LOCALAPPDATA\powershell-cache"
if (-not (Test-Path -LiteralPath $_shellCacheDir)) { New-Item -ItemType Directory -Path $_shellCacheDir -Force | Out-Null }
$_cacheMaxAge = (Get-Date).AddDays(-7)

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
        [string]$BinaryName = ""
    )
    $cacheFile = Join-Path -Path $_shellCacheDir -ChildPath "$Name.ps1"
    $tmpFile = "$cacheFile.tmp"
    $binPath = if ($BinaryName) { Resolve-CmdPath -Name $BinaryName } else { $null }
    $binMtime = if ($binPath) { (Get-Item -LiteralPath $binPath).LastWriteTimeUtc } else { $null }

    if (-not (Test-Path -LiteralPath $cacheFile)) {
        $needsRefresh = $true
    }
    elseif ($null -ne $binMtime) {
        $needsRefresh = (Get-Item -LiteralPath $cacheFile).LastWriteTimeUtc -ne $binMtime
    }
    else {
        $needsRefresh = (Get-Item -LiteralPath $cacheFile).LastWriteTime -lt $_cacheMaxAge
    }

    if ($needsRefresh) {
        $initScript = _Get-InitScript -Name $Name -Generator $Generator
        if (-not [string]::IsNullOrWhiteSpace($initScript)) {
            try {
                Set-Content -LiteralPath $tmpFile -Value $initScript -Encoding utf8NoBOM
                if ($null -ne $binMtime) {
                    (Get-Item -LiteralPath $tmpFile).LastWriteTimeUtc = $binMtime
                }
                Move-Item -LiteralPath $tmpFile -Destination $cacheFile -Force
            }
            catch {
                Remove-Item -LiteralPath $tmpFile -Force -ErrorAction Ignore
                Write-Warning "Skipping cache update for '$Name': $($_.Exception.Message)"
            }
        }
    }

    if (Test-Path -LiteralPath $cacheFile) {
        $prevErrorAction = $ErrorActionPreference
        try {
            $ErrorActionPreference = "Stop"
            . $cacheFile
        }
        catch {
            Write-Warning "Skipping cached init for '$Name': $($_.Exception.Message)"
        }
        finally {
            $ErrorActionPreference = $prevErrorAction
        }
    }
}

function Update-ShellCache {
    Remove-Item (Join-Path -Path $_shellCacheDir -ChildPath "*.ps1") -Force -ErrorAction Ignore
    Write-Host "Shell init cache cleared. Restart your shell to regenerate." -ForegroundColor Yellow
}

# --- PSReadLine ---
# Guard against non-interactive hosts (bootstrap/scripts/redirected output).
$canUsePSReadLine = $Host.Name -eq "ConsoleHost" -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected
if ($canUsePSReadLine) {
    Import-Module PSReadLine -ErrorAction Ignore
}
if ($canUsePSReadLine -and (Get-Module -Name PSReadLine)) {
    try {
        # InlineView gives ghost-text suggestions without clashing with Atuin's TUI.
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin
        Set-PSReadLineOption -PredictionViewStyle InlineView
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        # Atuin owns UpArrow and Ctrl+R for history search -- don't compete.
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
        Set-PSReadLineKeyHandler -Key "Ctrl+f" -Function ForwardWord
    }
    catch {
        Write-Verbose "Skipping PSReadLine customization: $($_.Exception.Message)"
    }
}

# --- Modules (lazy-loaded for faster startup) ---
$_modulesLoaded = $false
function _Load-Module {
    if ($script:_modulesLoaded) { return }
    $script:_modulesLoaded = $true
    Import-Module Terminal-Icons -ErrorAction Ignore
    Import-Module PSFzf -ErrorAction Ignore
    if (Get-Command -Name Set-PsFzfOption -ErrorAction Ignore) {
        # Atuin owns Ctrl+R for history search; PSFzf handles Ctrl+T for file finding only.
        Set-PsFzfOption -PSReadlineChordProvider "Ctrl+t"
    }

    # Init Atuin after modules so its keybindings (Ctrl+R, UpArrow) always win.
    # Bypass cache when ATUIN_NOBIND is set so session bindings stay accurate.
    if ((Test-Cmd -Name "atuin") -and (Get-Module -Name PSReadLine)) {
        if (Test-Path -LiteralPath "Env:ATUIN_NOBIND") {
            $atuinInit = _Get-InitScript -Name "atuin" -Generator { atuin init powershell }
            if (-not [string]::IsNullOrWhiteSpace($atuinInit)) {
                . ([scriptblock]::Create($atuinInit))
            }
        }
        else {
            _Get-CachedInit -Name "atuin" -BinaryName "atuin" -Generator { atuin init powershell }
        }
    }
}
# Defer module loading until first prompt (interactive console only)
if ($canUsePSReadLine) {
    Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -SupportEvent -Action { _Load-Module } | Out-Null
}

# --- Shell inits ---
if (Test-Cmd -Name "zoxide") {
    _Get-CachedInit -Name "zoxide" -BinaryName "zoxide" -Generator { zoxide init powershell }
}

if (Test-Cmd -Name "direnv") {
    _Get-CachedInit -Name "direnv" -BinaryName "direnv" -Generator { direnv hook pwsh }
}

if (Test-Cmd -Name "eza") {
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

if (Test-Cmd -Name "bat") {
    Set-Alias -Name cat -Value bat -Option AllScope -Force
}

function vim { nvim @Args }
function v { nvim @Args }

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

if (Test-Cmd -Name "code-insiders") {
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

if ($canUsePSReadLine -and (Test-Cmd -Name "starship")) {
    _Get-CachedInit -Name "starship-full" -BinaryName "starship" -Generator { starship init powershell --print-full-init }
    # Starship replaces global:prompt, so chain zoxide's directory hook via Starship's precmd
    # to keep directory tracking working without disturbing $? or $LASTEXITCODE for Atuin.
    if (Test-Path -Path Function:\__zoxide_hook) {
        function Invoke-Starship-PreCommand {
            $null = __zoxide_hook
        }
    }
}

# Machine-specific untracked overrides (tokens, work aliases, env vars).
$_localProfile = Join-Path -Path $env:XDG_CONFIG_HOME -ChildPath "powershell\local.ps1"
if (Test-Path -LiteralPath $_localProfile) {
    . $_localProfile
}
