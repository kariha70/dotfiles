function Write-Step {
    param([Parameter(Mandatory)][string]$Message)
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Test-EnvFlag {
    param([Parameter(Mandatory)][string]$Name)
    $value = [string][Environment]::GetEnvironmentVariable($Name)
    return $value.Trim() -in '1', 'true', 'yes', 'y', 'on'
}

function Test-CommandExist {
    param([Parameter(Mandatory)][string]$Name)
    return $null -ne (Get-Command -Name $Name -ErrorAction Ignore)
}

function Update-SessionPath {
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $sources = @(
        $env:Path
        [Environment]::GetEnvironmentVariable('Path', 'Machine')
        [Environment]::GetEnvironmentVariable('Path', 'User')
    )
    $merged = foreach ($source in $sources) {
        foreach ($entry in ($source -split ';')) {
            $trimmed = $entry.Trim()
            if ($trimmed -and $seen.Add($trimmed.TrimEnd('\'))) { $trimmed }
        }
    }
    $env:Path = $merged -join ';'
}

function Ensure-Directory {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

function Get-CurrentTimestamp {
    return [DateTime]::Now.ToString('yyyyMMdd_HHmmss')
}

function Get-ArchitectureToken {
    $arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
    if ($arch -notin 'x64', 'arm64') { throw "Unsupported architecture: $arch" }
    return $arch
}
