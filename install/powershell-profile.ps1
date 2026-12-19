Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path -Path $ScriptDir -ChildPath "lib/helpers.ps1")

if (-not $IsWindows) {
    throw "install/powershell-profile.ps1 is intended for Windows hosts."
}

Write-Step "Installing PowerShell profile dependencies..."

$modules = @("Terminal-Icons", "PSFzf")
$installed = @(Get-Module -ListAvailable -Name $modules | Select-Object -ExpandProperty Name)
$missing = @($modules | Where-Object { $_ -notin $installed })

if ($missing.Count -gt 0 -and (Get-Command -Name Get-PSRepository -ErrorAction SilentlyContinue)) {
    $gallery = Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue
    if ($gallery -and $gallery.InstallationPolicy -ne "Trusted") {
        Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
    }
}

foreach ($name in $missing) {
    try {
        Install-Module -Name $name -Scope CurrentUser -Repository PSGallery -AllowClobber -Force
        Write-Step "Installed PowerShell module: $name"
    } catch {
        Write-Warning "Failed to install optional PowerShell module $name."
    }
}

Write-Step "PowerShell profile dependency setup complete."
