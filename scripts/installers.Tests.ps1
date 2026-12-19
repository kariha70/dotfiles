Describe "Windows Git configuration" -Skip:(-not $IsWindows) {
    BeforeEach {
        $testHome = (New-Item -ItemType Directory -Path (Join-Path $TestDrive ([guid]::NewGuid()))).FullName
        $testConfig = Join-Path $testHome ".gitconfig.local"
        $savedEnv = @{}
        foreach ($name in "Path", "GIT_CONFIG_GLOBAL", "GH_CONFIG_DIR", "GH_HOST", "SKIP_GIT_SSH", "SKIP_GIT_SIGNING", "SKIP_GIT_CREDENTIALS") {
            $savedEnv[$name] = [Environment]::GetEnvironmentVariable($name)
        }
        $env:GIT_CONFIG_GLOBAL = Join-Path $TestDrive "global"
        $env:GH_CONFIG_DIR = $testHome
        $env:GH_HOST = $null
        $env:SKIP_GIT_SSH = "1"
        $env:SKIP_GIT_SIGNING = "1"
        $env:SKIP_GIT_CREDENTIALS = "0"

        $gitCalls = [System.Collections.Generic.List[string]]::new()
        $ghCalls = [System.Collections.Generic.List[string]]::new()
        function Invoke-GitInstaller {
            & (Join-Path $PSScriptRoot "../install/git-config.ps1") -HomePath $testHome
        }
        function git {
            if ($args[2] -ne $testConfig) { throw "Expected Git to use the test config" }
            $gitCalls.Add($args -join " ")
            & git.exe @args
        }
        function gh {
            if ($env:GIT_CONFIG_GLOBAL -ne $testConfig) { throw "Expected gh to use the test config" }
            $ghCalls.Add($args -join " ")
            # Simulate gh before the first login.
            Set-Variable -Name LASTEXITCODE -Scope 1 -Value 1
        }
    }

    AfterEach {
        foreach ($name in $savedEnv.Keys) {
            [Environment]::SetEnvironmentVariable($name, $savedEnv[$name])
        }
    }

    It "reads the config once and repairs only the changed helper" {
        Invoke-GitInstaller
        $env:GIT_CONFIG_GLOBAL | Should -Be (Join-Path $TestDrive "global")
        git.exe config --file $testConfig --get credential.https://github.com.helper | Should -Be "!gh auth git-credential"
        git.exe config --file $testConfig credential.https://gist.github.com.helper stale
        $gitCalls.Clear()

        Invoke-GitInstaller
        $gitCalls.Count | Should -Be 2
        $gitCalls[0] | Should -Match '--list'
        $gitCalls[1] | Should -Match '--replace-all credential\.https://gist\.github\.com\.helper'
        git.exe config --file $testConfig --get credential.https://gist.github.com.helper | Should -Be "!gh auth git-credential"
    }

    It "preserves gh's helper resets and configures only newly discovered hosts" {
        foreach ($domain in "github.com", "gist.github.com", "old.example.com") {
            Add-Content -LiteralPath $testConfig -Value @"
[credential "https://$domain"]
    helper =
    helper = !'C:/Program Files/GitHub CLI/gh.exe' auth git-credential
"@
        }
        $hostsFile = Join-Path $testHome "hosts.yml"
        Set-Content -LiteralPath $hostsFile -Value "old.example.com:`n    user: example"
        Invoke-GitInstaller
        $gitCalls.Count | Should -Be 1
        $ghCalls.Count | Should -Be 0

        Add-Content -LiteralPath $hostsFile -Value "new.example.com:`n    user: example"
        Invoke-GitInstaller
        $ghCalls | Should -Be @("auth setup-git --hostname new.example.com")
        $gitCalls.Count | Should -Be 2
    }

    It "repairs a changed signing setting without rewriting the others" {
        $env:SKIP_GIT_SIGNING = "0"
        $env:SKIP_GIT_CREDENTIALS = "1"
        Mock Test-Path -ParameterFilter { $LiteralPath -like '*\op-ssh-sign.exe' } { $true }
        Invoke-GitInstaller
        git.exe config --file $testConfig commit.gpgsign false
        $gitCalls.Clear()

        Invoke-GitInstaller
        $gitCalls.Count | Should -Be 2
        $gitCalls[1] | Should -Match '--replace-all commit\.gpgsign true'
        $ghCalls.Count | Should -Be 0
    }

    It "does no work when all three settings are skipped" {
        $env:SKIP_GIT_CREDENTIALS = "1"
        Invoke-GitInstaller
        $gitCalls.Count | Should -Be 0
        $ghCalls.Count | Should -Be 0
        $testConfig | Should -Not -Exist
    }
}

Describe "Windows PowerShell profile dependencies" -Skip:(-not $IsWindows) {
    It "checks both modules once and skips PSGallery when both are installed" {
        Mock Get-Module -ParameterFilter { $ListAvailable -and $Name -contains "PSFzf" } {
            [pscustomobject]@{ Name = "PSFzf" }
            [pscustomobject]@{ Name = "Terminal-Icons" }
        }
        Mock Get-PSRepository {}
        Mock Install-Module {}

        & (Join-Path $PSScriptRoot "../install/powershell-profile.ps1")
        Should -Invoke Get-Module -Exactly -Times 1 -ParameterFilter {
            $ListAvailable -and $Name -contains "Terminal-Icons" -and $Name -contains "PSFzf"
        }
        Should -Invoke Get-PSRepository -Times 0
        Should -Invoke Install-Module -Times 0
    }
}

Describe "Windows font installation" -Skip:(-not $IsWindows) {
    BeforeEach {
        $script:savedLocalAppData = $env:LOCALAPPDATA
        $env:LOCALAPPDATA = $TestDrive
        Mock Test-Path -ParameterFilter { $LiteralPath -like 'HKCU:*\Fonts' } { $true }
        Mock Get-Item -ParameterFilter { $LiteralPath -like 'HKCU:*\Fonts' } {
            $registry = [pscustomobject]@{}
            $registry | Add-Member -MemberType ScriptMethod -Name GetValue -Value {
                param($name)
                if ($name -ne "MesloLGS NF Regular (TrueType)") { $name.Replace(" (TrueType)", ".ttf") }
            }
            $registry
        }
        Mock New-ItemProperty {}
        Mock Invoke-WebRequest { Set-Content -LiteralPath $OutFile -Value "invalid font" }
    }

    AfterEach {
        $env:LOCALAPPDATA = $script:savedLocalAppData
    }

    It "repairs only the missing registration for verified fonts" {
        Mock Test-Path -ParameterFilter { $LiteralPath -like '*.ttf' } { $true }
        Mock Get-FileHash {
            $pins = & (Join-Path $PSScriptRoot "../install/versions.ps1")
            $style = ([IO.Path]::GetFileNameWithoutExtension($LiteralPath) -replace '^MesloLGS NF ', '') -replace ' ', '_'
            [pscustomobject]@{ Hash = $pins["MESLO_${style}_TTF_SHA256"] }
        }
        Mock New-TemporaryFile { throw "Unexpected temporary file" }

        & (Join-Path $PSScriptRoot "../install/fonts.ps1")
        Should -Invoke Invoke-WebRequest -Times 0
        Should -Invoke New-ItemProperty -Exactly -Times 1
        Should -Invoke New-ItemProperty -ParameterFilter { $Value -eq "MesloLGS NF Regular.ttf" }
    }

    It "rejects a corrupt download before copying or registering it" {
        { & (Join-Path $PSScriptRoot "../install/fonts.ps1") } | Should -Throw '*SHA256 mismatch*'
        Join-Path $TestDrive "Microsoft/Windows/Fonts/MesloLGS NF Regular.ttf" | Should -Not -Exist
        Should -Invoke New-ItemProperty -Times 0
    }
}
