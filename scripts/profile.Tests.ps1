# Requires Pester 5. Run each scenario in a clean pwsh so it cannot change the caller's aliases or environment.
Describe 'Windows PowerShell profile' -Skip:(-not $IsWindows) {
    BeforeAll {
        $profilePath = (Resolve-Path "$PSScriptRoot/../windows/powershell/Microsoft.PowerShell_profile.ps1").Path

        function Invoke-ProfileTest {
            param([scriptblock]$Check, [switch]$Full)

            $root = Join-Path $TestDrive ([guid]::NewGuid().ToString())
            $null = New-Item -ItemType Directory -Path "$root/.config/powershell", "$root/.cargo/bin" -Force
            Set-Content "$root/.config/ripgreprc" '--smart-case'
            Set-Content "$root/.config/powershell/local.ps1" 'function Get-LocalOverride { $env:XDG_CONFIG_HOME }'
            Set-Content "$root/zoxide.cmd" '@echo function Get-ZoxideTest { 42 }'

            $result = & "$PSHOME/pwsh.exe" -NoProfile -NonInteractive -Command {
                param($root, $profilePath, $full, $check)
                $ErrorActionPreference = 'Stop'
                $env:USERPROFILE = $env:LOCALAPPDATA = $env:PATH = $root
                $env:XDG_CONFIG_HOME = $env:RIPGREP_CONFIG_PATH = $null
                $env:DOTFILES_POWERSHELL_FULL = $full
                . $profilePath
                & ([scriptblock]::Create($check))
            } -Args $root, $profilePath, ([int]$Full.IsPresent), $Check.ToString()
            $LASTEXITCODE | Should -Be 0
            $result
        }
    }

    It 'keeps the environment and local overrides without loading tools or replacing built-in aliases' {
        $result = Invoke-ProfileTest {
            (Get-LocalOverride) -eq "$root\.config"
            $env:RIPGREP_CONFIG_PATH -eq "$root\.config\ripgreprc"
            $env:PATH -eq "$root\.cargo\bin;$root"
            -not [IO.Directory]::Exists("$root\powershell-cache")
            -not (Get-Module PSReadLine, PSFzf, Terminal-Icons, Atuin)
            (Get-Alias gc, gcm, gl, gp).Definition -join ','
        }
        $result | Should -Be @($true, $true, $true, $true, $true, 'Get-Content,Get-Command,Get-Location,Get-ItemProperty')
    }

    It 'recognizes abbreviated host switches even when the terminal streams are not redirected' {
        # Exercise the argument decision separately because Pester redirects the child's output.
        $result = Invoke-ProfileTest {
            foreach ($option in '-co', '--Comm', '/Comman', '-fi', '-fil', '-en', '-encod', '-ec', '-cwa') {
                if (Test-InteractivePwsh @('pwsh.exe', '-NoLogo', $option, 'gc file.txt', '-NoExit')) {
                    throw "Unexpected interactive mode for $option"
                }
            }
            Test-InteractivePwsh @('pwsh.exe', '-NoE', '-co', 'Get-Date')
            Test-InteractivePwsh @('pwsh.exe', '-NoE', '-NonI', '-co', 'Get-Date')
            Test-InteractivePwsh @('pwsh.exe', '-Config', 'Example', '-ExecutionPolicy', 'RemoteSigned')
        }
        $result | Should -Be @($true, $false, $true)
    }

    It 'opts scripts into the Git shortcuts and keeps cached functions in profile scope' {
        $result = Invoke-ProfileTest -Full {
            function git { $args -join '|' }
            & (Get-Command gc) --amend
            & (Get-Command gcm) 'two words'
            & (Get-Command gl) -5
            & (Get-Command gp) --rebase
            Get-ZoxideTest
            (Get-LocalOverride) -eq "$root\.config"
        }
        $result | Should -Be @('commit|--amend', 'commit|-m|two words', 'log|--oneline|--graph|--decorate|-5', 'pull|--rebase', 42, $true)
    }

    It 'publishes complete scripts when four cold starts update the same cache entry' {
        $result = Invoke-ProfileTest -Full {
            $gate = [Threading.Barrier]::new(4)
            try {
                1..4 | ForEach-Object -Parallel {
                    $WarningPreference = 'Stop'
                    . $using:profilePath
                    $barrier = $using:gate
                    $writer = $_
                    $global:LASTEXITCODE = 0
                    $path = _Get-CachedInit -Name race -Generator {
                        if (-not $barrier.SignalAndWait(10000)) { throw 'Writers did not meet' }
                        "function Get-Writer { $writer }"
                    }
                    . $path
                    Get-Writer
                }
                [IO.Directory]::GetFiles("$root\powershell-cache", '*.tmp').Length
            }
            finally {
                $gate.Dispose()
            }
        }
        $result | Should -HaveCount 5
        $result[0..3] | Should -BeIn @(1, 2, 3, 4)
        $result[4] | Should -Be 0
    }
}
