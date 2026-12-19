# Run in a terminal to include PSReadLine and the first prompt. Redirected runs measure script startup.
[CmdletBinding()]
param(
    [ValidateRange(1, 50)][int]$Runs = 5,
    [switch]$IncludeBootstrap
)

$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'This benchmark requires Windows.' }
$root = Split-Path -Parent $PSScriptRoot
$sampleFile = New-TemporaryFile
try {
    $samples = foreach ($run in 1..$Runs) {
        # Inherit the console streams so the profile can detect an interactive host.
        # The child exits explicitly after the first prompt. Module imports run last.
        $child = {
            try {
                $root = $env:DOTFILES_BENCH_ROOT
                $file = $env:DOTFILES_BENCH_FILE
                $timer = [Diagnostics.Stopwatch]::StartNew()
                . "$root/windows/powershell/Microsoft.PowerShell_profile.ps1"
                $result = [ordered]@{ Profile = $timer.Elapsed.TotalMilliseconds }
                if ($canUsePSReadLine) {
                    $null = prompt
                    $result.FirstPromptIncludingProfile = $timer.Elapsed.TotalMilliseconds
                }
                foreach ($module in 'Terminal-Icons', 'PSFzf') {
                    if (-not (Get-Module $module) -and (Get-Module -ListAvailable $module)) {
                        $timer.Restart()
                        Import-Module $module -ErrorAction Stop
                        $result[$module] = $timer.Elapsed.TotalMilliseconds
                    }
                }
                [IO.File]::WriteAllText($file, ($result | ConvertTo-Json))
                exit 0
            } catch {
                Write-Error $_
                exit 1
            }
        }
        $start = [Diagnostics.ProcessStartInfo]::new("$PSHOME/pwsh.exe")
        $start.UseShellExecute = $false
        $start.Environment['DOTFILES_BENCH_ROOT'] = $root
        $start.Environment['DOTFILES_BENCH_FILE'] = $sampleFile.FullName
        foreach ($arg in '-NoLogo', '-NoProfile', '-NoExit', '-Command', $child.ToString()) {
            $start.ArgumentList.Add($arg)
        }
        $process = [Diagnostics.Process]::Start($start)
        try {
            $process.WaitForExit()
            if ($process.ExitCode) { throw "Benchmark child failed with exit code $($process.ExitCode)" }
        } finally {
            $process.Dispose()
        }
        Get-Content -LiteralPath $sampleFile.FullName -Raw | ConvertFrom-Json -AsHashtable
    }
    foreach ($name in @($samples)[0].Keys) {
        $values = @($samples | ForEach-Object { $_[$name] } | Sort-Object)
        $mid = [int][Math]::Floor($values.Count / 2)
        $median = ($values[$mid] + $values[$values.Count - 1 - $mid]) / 2
        [pscustomobject]@{ Measurement = $name; MedianMs = [Math]::Round($median, 1); Runs = $values.Count }
    }
} finally {
    Remove-Item -LiteralPath $sampleFile.FullName -Force
}

if ($IncludeBootstrap) {
    # These are real bootstrap runs. The same SKIP_* flags apply as in a normal run.
    foreach ($pass in 1, 2) {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        & "$PSHOME/pwsh.exe" -NoLogo -NoProfile -File "$root/bootstrap.ps1"
        if ($LASTEXITCODE) { throw "Bootstrap failed with exit code $LASTEXITCODE" }
        Write-Host "Bootstrap pass $pass took $($timer.ElapsedMilliseconds) ms."
    }
}
