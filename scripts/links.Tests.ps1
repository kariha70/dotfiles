BeforeAll {
    . (Join-Path $PSScriptRoot '../install/lib/helpers.ps1')
    $script:directoryLink = if ($IsWindows) { 'Junction' } else { 'SymbolicLink' }
}

Describe 'Managed copies' {
    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $source = Join-Path $root 'source'
        $target = Join-Path $root 'managed copy'
        $script:marker = Get-ManagedCopyMarkerPath $target
        Ensure-Directory "$source/lua"
        Set-Content -LiteralPath "$source/lua/init.lua" -Value 'first'
    }

    It 'falls back when both link types fail and leaves files and marker untouched on a rerun' {
        Mock New-Item { throw 'Links disabled' } -ParameterFilter { $ItemType -in 'SymbolicLink', 'Junction' }
        New-DotfileLink $source $target -WarningAction SilentlyContinue
        Get-ManagedCopySourcePath $target | Should -Be $source
        $file = "$target/lua/init.lua"
        Get-Content -LiteralPath $file | Should -Be 'first'
        $stamp = [datetime]::UtcNow.AddDays(-1)
        [IO.File]::SetLastWriteTimeUtc($file, $stamp)
        [IO.File]::SetLastWriteTimeUtc($script:marker, $stamp)

        New-DotfileLink $source $target

        [IO.File]::GetLastWriteTimeUtc($file) | Should -Be $stamp
        [IO.File]::GetLastWriteTimeUtc($script:marker) | Should -Be $stamp
        Should -Invoke New-Item -Exactly -Times 2 -ParameterFilter { $ItemType -in 'SymbolicLink', 'Junction' }
    }

    It 'updates changed files, restores missing files and preserves unrelated local files' {
        Set-Content -LiteralPath "$source/[config]" -Value 'same'
        Sync-ManagedCopy $source $target | Should -BeTrue
        $stamp = [datetime]::UtcNow.AddDays(-1)
        [IO.File]::SetLastWriteTimeUtc("$target/[config]", $stamp)
        Set-Content -LiteralPath "$target/lua/local.lua" -Value 'local'
        Set-Content -LiteralPath "$source/lua/init.lua" -Value 'other'
        Set-Content -LiteralPath "$source/.new" -Value 'added'
        Ensure-Directory "$source/empty"

        Sync-ManagedCopy $source $target | Should -BeTrue
        [IO.File]::GetLastWriteTimeUtc("$target/[config]") | Should -Be $stamp
        Get-Content -LiteralPath "$target/lua/init.lua" | Should -Be 'other'
        Get-Content -LiteralPath "$target/lua/local.lua" | Should -Be 'local'
        Get-Content -LiteralPath "$target/.new" | Should -Be 'added'
        Test-Path -LiteralPath "$target/empty" -PathType Container | Should -BeTrue
        Remove-Item -LiteralPath "$target/.new"
        Sync-ManagedCopy $source $target | Should -BeTrue
        Get-Content -LiteralPath "$target/.new" | Should -Be 'added'
        Sync-ManagedCopy $source $target | Should -BeFalse
        Get-ChildItem -LiteralPath $target -Recurse -Filter '*.backup.*' | Should -BeNullOrEmpty
    }

    It 'removes only unchanged copies and empty managed directories when sources disappear' {
        Ensure-Directory "$source/obsolete"
        Set-Content -LiteralPath "$source/obsolete/file" -Value 'old'
        Set-Content -LiteralPath "$source/lua/edited.lua" -Value 'original'
        Sync-ManagedCopy $source $target | Should -BeTrue
        Set-Content -LiteralPath "$target/lua/edited.lua" -Value 'edited'
        Set-Content -LiteralPath "$target/lua/local.lua" -Value 'local'
        Remove-Item -LiteralPath "$source/lua", "$source/obsolete" -Recurse

        Sync-ManagedCopy $source $target | Should -BeTrue
        Test-Path -LiteralPath "$target/obsolete" | Should -BeFalse
        Test-Path -LiteralPath "$target/lua/init.lua" | Should -BeFalse
        Get-Content -LiteralPath "$target/lua/edited.lua" | Should -Be 'edited'
        Get-Content -LiteralPath "$target/lua/local.lua" | Should -Be 'local'
        Sync-ManagedCopy $source $target | Should -BeFalse
    }

    It 'keeps local edits until the source changes and then backs them up once' {
        Sync-ManagedCopy $source $target | Should -BeTrue
        Set-Content -LiteralPath "$target/lua/init.lua" -Value 'local'
        Sync-ManagedCopy $source $target | Should -BeFalse
        Get-Content -LiteralPath "$target/lua/init.lua" | Should -Be 'local'
        Set-Content -LiteralPath "$source/lua/init.lua" -Value 'second'

        New-DotfileLink $source $target -Timestamp 'update'
        Get-Content -LiteralPath "$target/lua/init.lua" | Should -Be 'second'
        Get-Content -LiteralPath "$target/lua/init.lua.backup.update" | Should -Be 'local'
        Sync-ManagedCopy $source $target | Should -BeFalse
    }

    It 'migrates a path-only marker without assuming ownership of old or differing files' {
        Ensure-Directory "$target/lua"
        Set-Content -LiteralPath $script:marker -Value $source
        Set-Content -LiteralPath "$target/lua/init.lua" -Value 'unknown'
        Set-Content -LiteralPath "$target/extra" -Value 'extra'

        New-DotfileLink $source $target -Timestamp 'migration'
        Get-Content -LiteralPath "$target/lua/init.lua.backup.migration" | Should -Be 'unknown'
        Get-Content -LiteralPath "$target/lua/init.lua" | Should -Be 'first'
        Get-Content -LiteralPath "$target/extra" | Should -Be 'extra'
        Get-ManagedCopySourcePath $target | Should -Be $source
        Sync-ManagedCopy $source $target | Should -BeFalse
    }

    It 'backs up a directory with local files if the source becomes a file' {
        Sync-ManagedCopy $source $target | Should -BeTrue
        Set-Content -LiteralPath "$target/lua/local" -Value 'local'
        Remove-Item -LiteralPath "$source/lua" -Recurse
        Set-Content -LiteralPath "$source/lua" -Value 'file'

        Sync-ManagedCopy $source $target -Timestamp 'change' | Should -BeTrue
        Get-Content -LiteralPath "$target/lua.backup.change/local" | Should -Be 'local'
        Get-Content -LiteralPath "$target/lua" | Should -Be 'file'
    }

    It 'does not copy linked source directories' {
        New-Item -ItemType $script:directoryLink -Path "$source/linked" -Target "$source/lua" | Out-Null
        { Sync-ManagedCopy $source $target } | Should -Throw '*linked source*'
        Test-Path -LiteralPath "$target/linked" | Should -BeFalse
    }

    It 'does not update or prune files through a replacement directory link' {
        Sync-ManagedCopy $source $target | Should -BeTrue
        Move-Item -LiteralPath "$target/lua" -Destination "$root/outside"
        New-Item -ItemType $script:directoryLink -Path "$target/lua" -Target "$root/outside" | Out-Null
        Set-Content -LiteralPath "$source/lua/init.lua" -Value 'new'

        { Sync-ManagedCopy $source $target } | Should -Throw '*linked target*'
        Remove-Item -LiteralPath "$source/lua" -Recurse
        Sync-ManagedCopy $source $target | Out-Null
        Get-Content -LiteralPath "$root/outside/init.lua" | Should -Be 'first'
    }

    It 'refreshes a OneDrive-style reparse point without removing it as a link' {
        $file = (Get-Item -LiteralPath "$source/lua/init.lua").FullName
        Set-Content -LiteralPath $target -Value 'original'
        Set-Content -LiteralPath $script:marker -Value $file
        $items = @{}
        foreach ($item in Get-Item -LiteralPath $target, $script:marker) {
            $item | Add-Member -NotePropertyName Attributes -NotePropertyValue ([IO.FileAttributes]::ReparsePoint) -Force
            $items[$item.FullName] = $item
        }
        Mock Get-Item -ParameterFilter { $LiteralPath -in $target, $script:marker } { $items[[string]$LiteralPath] }
        Mock Remove-Item -ParameterFilter { $LiteralPath -eq $target } { throw 'Unexpected unlink' }
        New-DotfileLink $file $target
        Get-Content -LiteralPath $target | Should -Be 'first'
        Get-ManagedCopySourcePath $target | Should -Be $file
    }

    It 'refuses to write through a hard-linked marker' {
        Set-Content -LiteralPath "$root/outside" -Value 'untouched'
        New-Item -ItemType HardLink -Path $script:marker -Target "$root/outside" | Out-Null

        { Sync-ManagedCopy $source $target } | Should -Throw '*linked target*'
        Get-Content -LiteralPath "$root/outside" | Should -Be 'untouched'
    }
}
