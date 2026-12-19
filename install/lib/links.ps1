function Backup-PathIfConflict {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [string]$Timestamp = (Get-CurrentTimestamp)
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return $null
    }

    $backupPath = "$Path.backup.$Timestamp"
    if (Test-Path -LiteralPath $backupPath) {
        throw "Backup already exists: $backupPath"
    }
    Move-Item -LiteralPath $Path -Destination $backupPath
    Write-Step "Backed up existing path: $Path -> $backupPath"
    return $backupPath
}

function Get-ManagedCopyMarkerPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TargetPath
    )

    return "$TargetPath.dotfiles-managed"
}

function Get-ManagedCopyTarget {
    param([string]$Path)

    try {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    } catch [System.Management.Automation.ItemNotFoundException] {
        return $null
    }
    # OneDrive placeholders also have ReparsePoint. Only actual links redirect writes.
    if ($item.LinkType) {
        throw "Cannot update a linked target: $Path"
    }
    return $item
}

function Get-ManagedCopyMarker {
    param([string]$TargetPath)

    $markerPath = Get-ManagedCopyMarkerPath -TargetPath $TargetPath
    $marker = Get-ManagedCopyTarget -Path $markerPath
    if ($marker) {
        if ($marker.PSIsContainer) {
            throw "Expected a regular managed copy marker: $markerPath"
        }
        # Line one is the original source path. Directory copies add a JSON manifest on line two.
        Get-Content -LiteralPath $markerPath -TotalCount 2
    }
}

function Get-ManagedCopySourcePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TargetPath
    )

    $content = Get-ManagedCopyMarker -TargetPath $TargetPath | Select-Object -First 1
    if ([string]::IsNullOrWhiteSpace($content)) {
        return $null
    }

    return $content.Trim()
}

function Set-ManagedCopySourcePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TargetPath,
        [Parameter(Mandatory = $true)]
        [string]$SourcePath
    )

    $markerPath = Get-ManagedCopyMarkerPath -TargetPath $TargetPath
    if ((Get-ManagedCopySourcePath -TargetPath $TargetPath) -ne $SourcePath) {
        Set-Content -LiteralPath $markerPath -Value $SourcePath -Encoding utf8NoBOM
    }
}

function Remove-ManagedCopyMarker {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TargetPath
    )

    $markerPath = Get-ManagedCopyMarkerPath -TargetPath $TargetPath
    if (Test-Path -LiteralPath $markerPath -PathType Leaf) {
        Remove-Item -LiteralPath $markerPath -Force
    }
}

function Remove-StaleManagedItem {
    param($Root, $Directory, $Previous, $Current)

    # Walk known directories on disk. Never use a path from the marker to delete a file.
    $changed = $false
    foreach ($item in Get-ChildItem -LiteralPath $Directory -Force) {
        $relative = [IO.Path]::GetRelativePath($Root, $item.FullName)
        $old = $Previous[$relative]
        if (-not $old -or $item.LinkType) {
            continue
        }

        if ($item.PSIsContainer -and $old -eq 'directory') {
            if (Remove-StaleManagedItem -Root $Root -Directory $item.FullName -Previous $Previous -Current $Current) {
                $changed = $true
            }
            if (-not $Current.Contains($relative) -and -not (Get-ChildItem -LiteralPath $item.FullName -Force)) {
                [IO.Directory]::Delete($item.FullName)
                $changed = $true
            }
        } elseif (-not $item.PSIsContainer -and -not $Current.Contains($relative)) {
            if ((Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash -eq $old) {
                Remove-Item -LiteralPath $item.FullName -Force
                $changed = $true
            }
        }
    }
    return $changed
}

function Sync-ManagedDirectory {
    param($SourcePath, $TargetPath, $Timestamp)

    $markerPath = Get-ManagedCopyMarkerPath -TargetPath $TargetPath
    $managedSource, $manifest = Get-ManagedCopyMarker -TargetPath $TargetPath
    $previous = @{}
    if (-not (Test-PathEquivalent -Left $managedSource -Right $SourcePath)) {
        $manifest = $null
    } elseif ($manifest) {
        $previous = ConvertFrom-Json -InputObject $manifest -AsHashtable
        if ($previous -isnot [System.Collections.IDictionary]) {
            throw "Invalid managed copy marker: $markerPath"
        }
    }

    $changed = -not (Test-Path -LiteralPath $TargetPath)
    Ensure-Directory -Path $TargetPath
    $targetRoot = (Get-Item -LiteralPath $TargetPath -Force).FullName
    $current = [ordered]@{}
    # PowerShell 7 lists links without descending into them unless -FollowSymlink is set.
    foreach ($item in Get-ChildItem -LiteralPath $SourcePath -Force -Recurse) {
        if ($item.LinkType -in 'SymbolicLink', 'Junction') {
            throw "Cannot copy a linked source: $($item.FullName)"
        }

        $relative = [IO.Path]::GetRelativePath($SourcePath, $item.FullName)
        $path = Join-Path $targetRoot $relative
        $target = Get-ManagedCopyTarget -Path $path
        if ($target -and $target.PSIsContainer -ne $item.PSIsContainer) {
            Backup-PathIfConflict -Path $path -Timestamp $Timestamp | Out-Null
            $target = $null
        }

        if ($item.PSIsContainer) {
            $current[$relative] = 'directory'
            if (-not $target) {
                Ensure-Directory -Path $path
                $changed = $true
            }
            continue
        }

        $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash
        $current[$relative] = $hash
        if ($target) {
            # Leave local edits alone while the source is unchanged.
            if ($previous[$relative] -eq $hash) {
                continue
            }
            $targetHash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
            if ($targetHash -eq $hash) {
                continue
            }
            # Without an earlier hash we cannot distinguish an old copy from a local edit.
            if ($targetHash -ne $previous[$relative]) {
                Backup-PathIfConflict -Path $path -Timestamp $Timestamp | Out-Null
            }
        }
        Copy-Item -LiteralPath $item.FullName -Destination $path -Force
        $changed = $true
    }

    $nextManifest = ConvertTo-Json -InputObject $current -Compress
    if ($manifest -cne $nextManifest) {
        if ($manifest -and (Remove-StaleManagedItem -Root $targetRoot -Directory $targetRoot -Previous $previous -Current $current)) {
            $changed = $true
        }
        Set-Content -LiteralPath $markerPath -Value $SourcePath, $nextManifest -Encoding utf8NoBOM
    }
    return $changed
}

function Sync-ManagedCopy {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourcePath,
        [Parameter(Mandatory = $true)]
        [string]$TargetPath,
        [string]$Timestamp = (Get-CurrentTimestamp)
    )

    if (-not (Test-Path -LiteralPath $SourcePath)) {
        throw "Managed copy source does not exist: $SourcePath"
    }

    $sourceItem = Get-Item -LiteralPath $SourcePath -Force
    $targetItem = Get-ManagedCopyTarget -Path $TargetPath
    if ($sourceItem.LinkType -in 'SymbolicLink', 'Junction') {
        throw "Cannot copy a linked source: $SourcePath"
    }
    if ($targetItem -and $targetItem.PSIsContainer -ne $sourceItem.PSIsContainer) {
        Backup-PathIfConflict -Path $TargetPath -Timestamp $Timestamp | Out-Null
        $targetItem = $null
    }

    if ($sourceItem.PSIsContainer) {
        return Sync-ManagedDirectory -SourcePath $sourceItem.FullName -TargetPath $TargetPath -Timestamp $Timestamp
    }

    if ($targetItem) {
        $sourceHash = (Get-FileHash -LiteralPath $SourcePath -Algorithm SHA256).Hash
        $targetHash = (Get-FileHash -LiteralPath $TargetPath -Algorithm SHA256).Hash
        if ($sourceHash -eq $targetHash) {
            return $false
        }
    }

    Copy-Item -LiteralPath $SourcePath -Destination $TargetPath -Force
    return $true
}

function Get-NormalizedPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    return [System.IO.Path]::GetFullPath($Path)
}

function Test-PathEquivalent {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Left,
        [AllowNull()]
        [string]$Right
    )

    if ([string]::IsNullOrWhiteSpace($Left) -or [string]::IsNullOrWhiteSpace($Right)) {
        return $false
    }

    $normalizedLeft = Get-NormalizedPath -Path $Left
    $normalizedRight = Get-NormalizedPath -Path $Right

    return [System.StringComparer]::OrdinalIgnoreCase.Equals($normalizedLeft, $normalizedRight)
}

function Get-LinkTargetPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [System.IO.FileSystemInfo]$Item
    )

    if ($Item.LinkType -notin 'SymbolicLink', 'Junction') {
        return $null
    }

    $rawTarget = $Item.Target
    if ($rawTarget -is [array]) {
        $rawTarget = $rawTarget[0]
    }

    if ([string]::IsNullOrWhiteSpace($rawTarget)) {
        return $null
    }

    if ([System.IO.Path]::IsPathRooted($rawTarget)) {
        return $rawTarget
    }

    $itemParent = Split-Path -Parent $Item.FullName
    return Join-Path -Path $itemParent -ChildPath $rawTarget
}

function New-DotfileLink {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourcePath,
        [Parameter(Mandatory = $true)]
        [string]$TargetPath,
        [string]$Timestamp = (Get-CurrentTimestamp)
    )

    if (-not (Test-Path -LiteralPath $SourcePath)) {
        throw "Source path does not exist: $SourcePath"
    }

    $sourceItem = Get-Item -LiteralPath $SourcePath -Force
    $sourceFullPath = Get-NormalizedPath -Path $sourceItem.FullName
    $targetParent = Split-Path -Parent $TargetPath
    $managedSource = Get-ManagedCopySourcePath -TargetPath $TargetPath
    if (-not [string]::IsNullOrWhiteSpace($targetParent)) {
        Ensure-Directory -Path $targetParent
    }

    if (Test-Path -LiteralPath $TargetPath) {
        $targetItem = Get-Item -LiteralPath $TargetPath -Force
        if ($targetItem.LinkType -in 'SymbolicLink', 'Junction') {
            $existingLinkTarget = Get-LinkTargetPath -Item $targetItem
            if (Test-PathEquivalent -Left $existingLinkTarget -Right $sourceFullPath) {
                Write-Step "Link already in place: $TargetPath"
                Remove-ManagedCopyMarker -TargetPath $TargetPath
                return
            }
            Remove-Item -LiteralPath $TargetPath -Force
        } else {
            if (Test-PathEquivalent -Left $managedSource -Right $sourceFullPath) {
                $changed = Sync-ManagedCopy -SourcePath $sourceFullPath -TargetPath $TargetPath -Timestamp $Timestamp
                if ($changed) {
                    Write-Step "Updated managed copy: $TargetPath"
                } else {
                    Write-Step "Managed copy already up to date: $TargetPath"
                }
                return
            }
            Backup-PathIfConflict -Path $TargetPath -Timestamp $Timestamp | Out-Null
        }
    }

    $linked = $false
    $linkMode = "SymbolicLink"

    try {
        New-Item -ItemType SymbolicLink -Path $TargetPath -Target $sourceFullPath -Force | Out-Null
        $linked = $true
    } catch {
        if ($sourceItem.PSIsContainer) {
            try {
                Write-Warning "Could not create symbolic link at $TargetPath; falling back to junction."
                New-Item -ItemType Junction -Path $TargetPath -Target $sourceFullPath -Force | Out-Null
                $linked = $true
                $linkMode = "Junction"
            } catch {
                $linked = $false
            }
        } else {
            $linked = $false
        }
    }

    if ($linked) {
        Remove-ManagedCopyMarker -TargetPath $TargetPath
        Write-Step "Linked ($linkMode) $TargetPath -> $sourceFullPath"
        return
    }

    Write-Warning "Could not create link at $TargetPath. Falling back to managed copy."
    $changed = Sync-ManagedCopy -SourcePath $sourceFullPath -TargetPath $TargetPath -Timestamp $Timestamp
    Set-ManagedCopySourcePath -TargetPath $TargetPath -SourcePath $sourceFullPath

    if ($changed) {
        Write-Step "Copied managed content to $TargetPath"
    } else {
        Write-Step "Managed copy already up to date: $TargetPath"
    }
}

function New-AgentInstructionLink {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$DotfilesDir,
        [Parameter(Mandatory)]
        [string]$HomePath,
        [Parameter(Mandatory)]
        [string]$ConfigHome,
        [string]$Timestamp = (Get-CurrentTimestamp)
    )

    # Git on Windows can check out the Unix symlinks as plain text.
    # Link every target directly to the guide so managed copies also get its contents.
    $source = Join-Path $DotfilesDir "ai/.agents/instructions.md"
    $targets = @(
        Join-Path $HomePath ".agents/instructions.md"
        Join-Path $HomePath ".claude/CLAUDE.md"
        Join-Path $HomePath ".codex/AGENTS.md"
        Join-Path $HomePath ".copilot/copilot-instructions.md"
        Join-Path $HomePath ".gemini/AGENTS.md"
        Join-Path $ConfigHome "opencode/AGENTS.md"
    )
    foreach ($target in $targets) {
        New-DotfileLink -SourcePath $source -TargetPath $target -Timestamp $Timestamp
    }
}
