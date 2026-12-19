BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    . "$root/install/lib/common.ps1"
    . "$root/install/lib/winget.ps1"

    function New-ListResult {
        param([string[]]$Installed, [string[]]$Updates = @())
        $format = '{0,-23} {1,-40} {2,-10} {3}'
        $lines = @(
            'Progress...'
            $format -f 'Nom', 'Id', 'Version', 'Disponible'
            '-' * 86
            foreach ($id in $Installed) {
                $available = if ($id -in $Updates) { '2.0' } else { '' }
                $format -f 'Tool  with spaces', $id, '1.0', $available
            }
        )
        return @{ ExitCode = 0; Output = $lines }
    }
}

Describe 'WinGet package selection' {
    BeforeEach {
        Mock Test-CommandExist { $true }
        Mock Get-Module {} -ParameterFilter { $Name -eq 'Microsoft.WinGet.Client' }
        Mock Update-SessionPath {}
        Mock Write-Step {}
        Mock Test-EnvFlag { $false }
        Mock Invoke-WingetCommand { throw "Unexpected WinGet operation: $Arguments" }
    }

    It 'uses one inventory per run for every bootstrap group and refreshes it next time' {
        $catalog = Import-PowerShellDataFile "$root/install/packages.psd1"
        $groups = 'PACKAGES', 'GIT_TOOLS', 'NVM', 'AI_TOOLS', 'RUST', 'EXTRAS'
        $ids = foreach ($group in $groups) { $catalog[$group].Id }
        Mock Invoke-WingetCommand { New-ListResult $ids } -ParameterFilter { $Arguments[0] -eq 'list' }
        Install-WingetGroup $groups
        Should -Invoke Invoke-WingetCommand -Exactly -Times 1
        Install-WingetGroup $groups
        Should -Invoke Invoke-WingetCommand -Exactly -Times 2
        Should -Invoke Update-SessionPath -Times 0
    }

    It 'preserves exact case-insensitive membership for a single result' {
        $inventory = ConvertFrom-WingetList (New-ListResult 'git.git').Output
        Get-WingetAction $inventory 'Git.Git' $false | Should -Be 'skip'
        Get-WingetAction $inventory 'Git' $false | Should -Be 'install'
    }

    It 'installs missing packages without another list call and refreshes PATH once' {
        Mock Invoke-WingetCommand { @{ ExitCode = 0x8A150014 } } -ParameterFilter { $Arguments[0] -eq 'list' }
        Mock Invoke-WingetCommand { @{ ExitCode = 0 } } -ParameterFilter { $Arguments[0] -eq 'install' -and '--no-upgrade' -in $Arguments }
        Install-WingetGroup NVM,RUST,NVM
        Should -Invoke Invoke-WingetCommand -Exactly -Times 1 -ParameterFilter { $Arguments[0] -eq 'list' }
        Should -Invoke Invoke-WingetCommand -Exactly -Times 2 -ParameterFilter { $Arguments[0] -eq 'install' }
        Should -Invoke Update-SessionPath -Exactly -Times 1
    }

    It 'only upgrades selected packages with an update' {
        Mock Test-EnvFlag { $true }
        Mock Invoke-WingetCommand {
            New-ListResult -Installed 'Rustlang.Rustup','CoreyButler.NVMforWindows','Git.Git' -Updates 'Git.Git','Rustlang.Rustup'
        } -ParameterFilter { $Arguments[0] -eq 'list' }
        Mock Invoke-WingetCommand { @{ ExitCode = 0 } } -ParameterFilter { $Arguments[0] -eq 'upgrade' -and 'Rustlang.Rustup' -in $Arguments }
        Install-WingetGroup RUST,NVM
        Should -Invoke Invoke-WingetCommand -Exactly -Times 2
        Should -Invoke Update-SessionPath -Exactly -Times 1
    }

    It 'falls back to exact queries on failed or unrecognized output: <code>' -ForEach @(@{ code = 1 }, @{ code = 0 }) {
        Mock Invoke-WingetCommand { @{ ExitCode = $code; Output = 'Unrecognized' } } -ParameterFilter { $Arguments.Count -eq 1 }
        Mock Invoke-WingetCommand { New-ListResult 'Rustlang.Rustup' } -ParameterFilter { '--exact' -in $Arguments }
        Install-WingetGroup RUST
        Should -Invoke Invoke-WingetCommand -Exactly -Times 1 -ParameterFilter { '--exact' -in $Arguments }
        Should -Invoke Update-SessionPath -Times 0
    }

    It 'never treats a failed exact query as evidence of a missing package' {
        Mock Invoke-WingetCommand { @{ ExitCode = 1 } } -ParameterFilter { $Arguments[0] -eq 'list' }
        { Install-WingetGroup RUST } | Should -Throw '*lookup failed*'
        Should -Invoke Invoke-WingetCommand -Times 0 -ParameterFilter { $Arguments[0] -eq 'install' }
    }

    It 'retries machine scope after no applicable user installer' {
        Mock Invoke-WingetCommand { @{ ExitCode = 0x8A150010 } } -ParameterFilter { 'user' -in $Arguments }
        Mock Invoke-WingetCommand { @{ ExitCode = 0 } } -ParameterFilter { 'machine' -in $Arguments }
        Invoke-WingetChange install 'Git.Git' | Should -Be 'Installed'
        Should -Invoke Invoke-WingetCommand -Exactly -Times 2
    }

    It 'does not retry unrelated failures' {
        Mock Invoke-WingetCommand { @{ ExitCode = 1; Output = 'Source offline' } }
        { Invoke-WingetChange install 'Git.Git' } | Should -Throw '*Source offline*'
        Should -Invoke Invoke-WingetCommand -Exactly -Times 1
    }
}

Describe 'Standalone and link-only entry points' {
    It 'runs link-only bootstrap without WinGet or writes to the real home' {
        $output = pwsh -NoProfile -NonInteractive -Command {
            param($repo)
            $env:PATH = ''
            $env:ONLY_LINK = $env:SKIP_LINK = $env:SKIP_GIT_CONFIG = '1'
            & "$repo/bootstrap.ps1"
        } -Args $root
        $LASTEXITCODE | Should -Be 0
        $output -join ' ' | Should -Match 'Dotfiles bootstrap complete'
    }

    It 'limits a standalone install to the requested group' {
        $output = pwsh -NoProfile -NonInteractive -Command {
            param($repo)
            $env:PSModulePath = "$PSHOME/Modules"
            function winget {
                if ($args[0] -ne 'list') { throw "Unexpected: $args" }
                $global:LASTEXITCODE = 0
                'Name   Id                 Version'
                '----------------------------------'
                'Rust   Rustlang.Rustup    1.0'
            }
            & "$repo/install/rust.ps1"
        } -Args $root
        $LASTEXITCODE | Should -Be 0
        $output -join ' ' | Should -Match '1 skipped, 0 failed'
    }
}
