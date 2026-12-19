function Invoke-WingetCommand {
    param([Parameter(Mandatory)][string[]]$Arguments)

    # Interpret WinGet HRESULTs here, without changing the caller's native preferences.
    $PSNativeCommandUseErrorActionPreference = $false
    $output = & winget @Arguments --source winget --accept-source-agreements --disable-interactivity 2>&1
    return @{ ExitCode = $LASTEXITCODE; Output = $output }
}

function New-WingetInventory {
    # Keep both sets inside the object. Returning a bare set enumerates it in PowerShell.
    return @{
        Installed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        Updates = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        Complete = $true
    }
}

function ConvertFrom-WingetList {
    param([string[]]$Lines)

    $inventory = New-WingetInventory
    $inventory.Complete = $false
    # A source-filtered table contains Name, Id, Version and optionally Available.
    # Use the column positions, not the translated labels or whitespace in app names.
    for ($i = 1; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -notmatch '^-{5,}\s*$') { continue }
        $columns = [regex]::Matches($Lines[$i - 1], '\S+')
        if ($columns.Count -notin 3, 4) { return $inventory }
        $start = $columns[1].Index
        $end = $columns[2].Index
        $inventory.Complete = $true
        for ($row = $i + 1; $row -lt $Lines.Count; $row++) {
            $line = $Lines[$row]
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            if ($line.Length -le $end -or $line[$start - 1] -ne ' ' -or $line[$end - 1] -ne ' ') {
                $inventory.Complete = $false
                continue
            }
            $id = $line.Substring($start, $end - $start).TrimEnd()
            if ($id -notmatch '^[\w.+-]+$') {
                # Truncated IDs and wide characters can shift console columns.
                $inventory.Complete = $false
                continue
            }
            $null = $inventory.Installed.Add($id)
            if ($columns.Count -eq 4 -and $line.TrimEnd().Length -gt $columns[3].Index) {
                $null = $inventory.Updates.Add($id)
            }
        }
        break
    }
    return $inventory
}

function Get-WingetInventory {
    if (Get-Module -ListAvailable -Name Microsoft.WinGet.Client) {
        try {
            $inventory = New-WingetInventory
            foreach ($package in (Microsoft.WinGet.Client\Get-WinGetPackage -Source winget -ErrorAction Stop)) {
                $null = $inventory.Installed.Add($package.Id)
                if ($package.IsUpdateAvailable) { $null = $inventory.Updates.Add($package.Id) }
            }
            return $inventory
        } catch {
            Write-Verbose "WinGet API unavailable, using CLI: $_"
        }
    }

    $result = Invoke-WingetCommand -Arguments @('list')
    if ($result.ExitCode -eq 0) {
        return ConvertFrom-WingetList -Lines @($result.Output)
    }
    $inventory = New-WingetInventory
    # APPINSTALLER_CLI_ERROR_NO_APPLICATIONS_FOUND is a valid empty inventory.
    $inventory.Complete = $result.ExitCode -eq 0x8A150014
    return $inventory
}

function Get-WingetAction {
    param([hashtable]$Inventory, [string]$Id, [bool]$Upgrade)

    if (-not $Inventory.Installed.Contains($Id)) {
        if ($Inventory.Complete) { return 'install' }

        # Only pay for an exact query when the bulk inventory was incomplete.
        $check = Invoke-WingetCommand -Arguments @('list', '--id', $Id, '--exact')
        if ($check.ExitCode -eq 0x8A150014) { return 'install' }
        if ($check.ExitCode -ne 0) { throw "WinGet lookup failed for $Id (exit $($check.ExitCode))." }
        $null = $Inventory.Installed.Add($Id)
        if ($Upgrade) {
            $single = ConvertFrom-WingetList -Lines @($check.Output)
            if ($single.Updates.Contains($Id) -or -not $single.Installed.Contains($Id)) { return 'upgrade' }
        }
    }
    if ($Upgrade -and $Inventory.Updates.Contains($Id)) { return 'upgrade' }
    return 'skip'
}

function Invoke-WingetChange {
    param([string]$Action, [string]$Id)

    $base = @($Action, '--id', $Id, '--exact', '--accept-package-agreements', '--silent')
    if ($Action -eq 'install') {
        # Protect the default no-upgrade policy even if the inventory changed.
        $base += '--no-upgrade'
        foreach ($scope in 'user', 'machine', '') {
            $arguments = $base
            if ($scope) { $arguments += '--scope', $scope }
            $result = Invoke-WingetCommand -Arguments $arguments
            # NO_APPLICABLE_INSTALLER is the only reason to retry with a different scope.
            if ($result.ExitCode -ne 0x8A150010) { break }
        }
        if ($result.ExitCode -in 0x8A150061, 0x8A15010D) { return 'Skipped' }
    } else {
        $result = Invoke-WingetCommand -Arguments $base
        if ($result.ExitCode -eq 0x8A15002B) { return 'Skipped' } # UPDATE_NOT_APPLICABLE
    }
    if ($result.ExitCode -ne 0) {
        throw "WinGet $Action failed for $Id (exit $($result.ExitCode)): $($result.Output -join ' ')"
    }
    if ($Action -eq 'upgrade') { return 'Upgraded' }
    return 'Installed'
}

function Install-WingetGroup {
    param([Parameter(Mandatory)][string[]]$Group)

    if (-not $IsWindows) { throw 'WinGet installation requires Windows.' }
    if (-not (Test-CommandExist -Name winget)) { throw 'Install App Installer from Microsoft Store and rerun bootstrap.' }

    $catalog = Import-PowerShellDataFile -LiteralPath "$PSScriptRoot/../packages.psd1"
    $upgrade = Test-EnvFlag -Name UPGRADE_PACKAGES
    $inventory = Get-WingetInventory
    $counts = @{ Installed = 0; Upgraded = 0; Skipped = 0; Failed = 0 }
    try {
        foreach ($name in $Group) {
            if (-not $catalog.ContainsKey($name)) { throw "Unknown WinGet group: $name" }
            foreach ($pkg in $catalog[$name]) {
                try {
                    $action = Get-WingetAction -Inventory $inventory -Id $pkg.Id -Upgrade $upgrade
                    if ($action -eq 'skip') {
                        $counts.Skipped++
                        continue
                    }
                    Write-Step "WinGet $action $($pkg.Name)..."
                    $status = Invoke-WingetChange -Action $action -Id $pkg.Id
                    $counts[$status]++
                    $null = $inventory.Installed.Add($pkg.Id)
                    $null = $inventory.Updates.Remove($pkg.Id)
                } catch {
                    $counts.Failed++
                    if (-not $pkg['Optional']) { throw }
                    Write-Warning "Optional package $($pkg.Name): $_"
                }
            }
        }
    } finally {
        if ($counts.Installed -or $counts.Upgraded) { Update-SessionPath }
        Write-Step "WinGet: $($counts.Installed) installed, $($counts.Upgraded) upgraded, $($counts.Skipped) skipped, $($counts.Failed) failed."
    }
}
