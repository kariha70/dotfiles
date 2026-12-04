[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path -Path $ScriptDir -ChildPath "lib/helpers.ps1")

if (-not $IsWindows) {
    throw "install/git-config.ps1 is intended for Windows hosts."
}

if (-not (Test-CommandExist -Name "git")) {
    Write-Step "Git not found; skipping local Git configuration."
    return
}

$homePath = [Environment]::GetFolderPath("UserProfile")
$gitLocal = Join-Path -Path $homePath -ChildPath ".gitconfig.local"

function Set-LocalGitConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Key,
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    & git config --file $gitLocal --replace-all $Key $Value
}

# Use Windows OpenSSH so Git can talk to the 1Password Windows SSH agent pipe.
if (Test-EnvFlag -Name "SKIP_GIT_SSH") {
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
if (Test-EnvFlag -Name "SKIP_GIT_SIGNING") {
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
if (Test-EnvFlag -Name "SKIP_GIT_CREDENTIALS") {
    Write-Step "Skipping GitHub credential helper (via SKIP_GIT_CREDENTIALS)."
} elseif (Test-CommandExist -Name "gh") {
    Write-Step "Configuring the GitHub CLI as Git credential helper..."
    Set-LocalGitConfig -Key "credential.https://github.com.helper" -Value "!gh auth git-credential"
    Set-LocalGitConfig -Key "credential.https://gist.github.com.helper" -Value "!gh auth git-credential"

    $savedNativePref = $PSNativeCommandUseErrorActionPreference
    $hadGitConfigGlobal = Test-Path -Path Env:GIT_CONFIG_GLOBAL
    $savedGitConfigGlobal = if ($hadGitConfigGlobal) { $env:GIT_CONFIG_GLOBAL } else { $null }
    try {
        $PSNativeCommandUseErrorActionPreference = $false
        & gh auth status *> $null
        if ($LASTEXITCODE -eq 0) {
            $env:GIT_CONFIG_GLOBAL = $gitLocal
            & gh auth setup-git *> $null
        }
    } finally {
        if ($hadGitConfigGlobal) {
            $env:GIT_CONFIG_GLOBAL = $savedGitConfigGlobal
        } else {
            Remove-Item -Path Env:GIT_CONFIG_GLOBAL -ErrorAction SilentlyContinue
        }
        $PSNativeCommandUseErrorActionPreference = $savedNativePref
    }
} else {
    Write-Step "GitHub CLI (gh) not found; skipping GitHub credential helper config."
}
