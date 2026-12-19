[CmdletBinding()]
param(
    [string]$HomePath = [Environment]::GetFolderPath("UserProfile")
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path -Path $ScriptDir -ChildPath "lib/helpers.ps1")

if (-not $IsWindows) {
    throw "install/git-config.ps1 is intended for Windows hosts."
}

$skipSsh = Test-EnvFlag -Name "SKIP_GIT_SSH"
$skipSigning = Test-EnvFlag -Name "SKIP_GIT_SIGNING"
$skipCredentials = Test-EnvFlag -Name "SKIP_GIT_CREDENTIALS"
if ($skipSsh -and $skipSigning -and $skipCredentials) {
    Write-Step "Skipping local Git configuration."
    return
}

# Pick up PATH entries added by winget installers earlier in this session.
Update-SessionPath

function Ensure-CommandOnPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [string[]]$FallbackPaths = @()
    )

    if (Test-CommandExist -Name $Name) {
        return $true
    }

    foreach ($candidate in $FallbackPaths) {
        if (-not [string]::IsNullOrWhiteSpace($candidate) -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            $dir = Split-Path -Parent $candidate
            $env:Path = if ([string]::IsNullOrWhiteSpace($env:Path)) { $dir } else { "$env:Path;$dir" }
            return (Test-CommandExist -Name $Name)
        }
    }

    return $false
}

$gitFallbacks = @()
if ($env:ProgramFiles) { $gitFallbacks += Join-Path -Path $env:ProgramFiles -ChildPath "Git\cmd\git.exe" }
if (${env:ProgramFiles(x86)}) { $gitFallbacks += Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath "Git\cmd\git.exe" }
if ($env:LOCALAPPDATA) { $gitFallbacks += Join-Path -Path $env:LOCALAPPDATA -ChildPath "Programs\Git\cmd\git.exe" }

if (-not (Ensure-CommandOnPath -Name "git" -FallbackPaths $gitFallbacks)) {
    Write-Step "Git not found; skipping local Git configuration."
    return
}

$gitLocal = Join-Path -Path $HomePath -ChildPath ".gitconfig.local"
$currentConfig = @{}
if (Test-Path -LiteralPath $gitLocal) {
    # Git separates keys and values with LF and terminates each record with NUL.
    # Keep the last value, including the command after gh's empty helper reset.
    $config = (& git config --file $gitLocal --null --list) -join "`n"
    foreach ($entry in $config -split "`0") {
        if ($entry) {
            $key, $value = $entry -split "`n", 2
            $currentConfig[$key] = $value
        }
    }
}

function Set-LocalGitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Key,
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    if ($currentConfig[$Key] -cne $Value) {
        & git config --file $gitLocal --replace-all $Key $Value
    }
}

# Use Windows OpenSSH so Git can talk to the 1Password Windows SSH agent pipe.
if ($skipSsh) {
    Write-Step "Skipping Git Windows OpenSSH configuration (via SKIP_GIT_SSH)."
} else {
    $windowsSsh = Join-Path -Path $env:SystemRoot -ChildPath "System32\OpenSSH\ssh.exe"
    if (Test-Path -LiteralPath $windowsSsh) {
        Write-Step "Configuring Git to use Windows OpenSSH..."
        Set-LocalGitConfig -Key "core.sshCommand" -Value ($windowsSsh -replace "\\", "/")
    } else {
        Write-Step "Windows OpenSSH not found at $windowsSsh; skipping core.sshCommand config."
    }
}

# Commit signing through the 1Password SSH agent.
if ($skipSigning) {
    Write-Step "Skipping Git commit signing (via SKIP_GIT_SIGNING)."
} else {
    $opSignCandidates = @(
        (Join-Path -Path $env:ProgramFiles -ChildPath "1Password\app\8\op-ssh-sign.exe"),
        (Join-Path -Path $env:LOCALAPPDATA -ChildPath "1Password\app\8\op-ssh-sign.exe")
    )
    $opSshSign = $opSignCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

    if ($opSshSign) {
        Write-Step "Configuring Git SSH commit signing via 1Password..."
        Set-LocalGitConfig -Key "gpg.format" -Value "ssh"
        Set-LocalGitConfig -Key "gpg.ssh.program" -Value ($opSshSign -replace "\\", "/")
        Set-LocalGitConfig -Key "commit.gpgsign" -Value "true"
    } else {
        Write-Step "1Password SSH signer (op-ssh-sign.exe) not found; skipping Git signing config."
    }
}

# HTTPS credentials for GitHub, Gist, and any additional gh-authenticated hosts.
if ($skipCredentials) {
    Write-Step "Skipping GitHub credential helper (via SKIP_GIT_CREDENTIALS)."
    return
}

$ghFallbacks = @()
if ($env:ProgramFiles) { $ghFallbacks += Join-Path -Path $env:ProgramFiles -ChildPath "GitHub CLI\gh.exe" }
if (${env:ProgramFiles(x86)}) { $ghFallbacks += Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath "GitHub CLI\gh.exe" }
if ($env:LOCALAPPDATA) {
    $ghFallbacks += Join-Path -Path $env:LOCALAPPDATA -ChildPath "Programs\GitHub CLI\gh.exe"
    $ghFallbacks += Join-Path -Path $env:LOCALAPPDATA -ChildPath "Microsoft\WinGet\Links\gh.exe"
}

if (-not (Ensure-CommandOnPath -Name "gh" -FallbackPaths $ghFallbacks)) {
    Write-Step "GitHub CLI (gh) not found; skipping GitHub credential helper config."
    return
}

# Read only top-level host names. `gh auth status` makes network requests.
$ghConfigDir = if ($env:GH_CONFIG_DIR) {
    $env:GH_CONFIG_DIR
} elseif ($env:XDG_CONFIG_HOME) {
    Join-Path $env:XDG_CONFIG_HOME "gh"
} elseif ($env:APPDATA) {
    Join-Path $env:APPDATA "GitHub CLI"
} else {
    Join-Path $HomePath ".config/gh"
}
$ghHosts = @("github.com")
if ($env:GH_HOST) { $ghHosts += $env:GH_HOST }
$hostsFile = Join-Path $ghConfigDir "hosts.yml"
if (Test-Path -LiteralPath $hostsFile) {
    foreach ($line in Get-Content -LiteralPath $hostsFile -ErrorAction SilentlyContinue) {
        if ($line -match '^[''"]?([\w.-]+(?::\d+)?)[''"]?:') { $ghHosts += $Matches[1] }
    }
}

function Set-GitHubHelper {
    param([string]$Hostname)

    $keys = @("credential.https://$Hostname.helper")
    if ($Hostname -eq "github.com" -or $Hostname -like "*.ghe.com") {
        $keys += "credential.https://gist.$Hostname.helper"
    }
    # gh writes its quoted executable path when it configures a signed-in host.
    $missing = @($keys | Where-Object {
        $currentConfig[$_] -notmatch '^!(?:.*[\\/])?gh(?:\.exe)?[''"]? auth git-credential$'
    })
    if (-not $missing) { return }

    Write-Step "Configuring the GitHub CLI as Git credential helper for $Hostname..."
    $savedGitConfigGlobal = $env:GIT_CONFIG_GLOBAL
    try {
        $PSNativeCommandUseErrorActionPreference = $false
        $env:GIT_CONFIG_GLOBAL = $gitLocal
        & gh auth setup-git --hostname $Hostname *> $null
        if ($LASTEXITCODE -eq 0) { return }
    } finally {
        $env:GIT_CONFIG_GLOBAL = $savedGitConfigGlobal
        $PSNativeCommandUseErrorActionPreference = $true
    }

    # Keep GitHub and Gist usable even before the first gh login.
    if ($Hostname -eq "github.com") {
        foreach ($key in $missing) {
            Set-LocalGitConfig -Key $key -Value "!gh auth git-credential"
        }
    }
}

foreach ($hostname in $ghHosts | Sort-Object -Unique) {
    Set-GitHubHelper -Hostname $hostname
}
