# Exercise the Windows link step without changing the runner's user profile.
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root "install/lib/helpers.ps1")

$testHome = Join-Path ([System.IO.Path]::GetTempPath()) "dotfiles-agents-$([guid]::NewGuid())"
$configHome = Join-Path $testHome "custom config"
$source = Join-Path $root "ai/.agents/instructions.md"
$paths = @(
    ".agents/instructions.md", ".claude/CLAUDE.md", ".codex/AGENTS.md",
    ".copilot/copilot-instructions.md", ".gemini/AGENTS.md", "custom config/opencode/AGENTS.md"
)

try {
    $copilot = Join-Path $testHome ".copilot/copilot-instructions.md"
    Ensure-Directory -Path (Split-Path -Parent $copilot)
    Set-Content -LiteralPath $copilot -Value "Original instructions"

    # Exercise managed-copy refresh even on hosts that allow symbolic links.
    $codex = Join-Path $testHome ".codex/AGENTS.md"
    Ensure-Directory -Path (Split-Path -Parent $codex)
    Set-Content -LiteralPath $codex -Value "Old managed copy"
    Set-ManagedCopySourcePath -TargetPath $codex -SourcePath $source

    foreach ($run in 1, 2) {
        New-AgentInstructionLinks -DotfilesDir $root -HomePath $testHome -ConfigHome $configHome -Timestamp "run$run"
        foreach ($path in $paths) {
            $target = Join-Path $testHome $path
            if ((Get-Content -LiteralPath $target -Raw) -cne (Get-Content -LiteralPath $source -Raw)) {
                throw "Incorrect instructions at $target"
            }
            $link = Get-LinkTargetPath -Item (Get-Item -LiteralPath $target -Force)
            if (-not $link) {
                $link = Get-ManagedCopySourcePath -TargetPath $target
            }
            if (-not (Test-PathEquivalent -Left $link -Right $source)) {
                throw "Unexpected instruction source for $target"
            }
        }
    }

    $backups = @(Get-ChildItem -LiteralPath $testHome -Recurse -Force -Filter "*.backup.*")
    if ($backups.Count -ne 1 -or (Get-Content -LiteralPath "$copilot.backup.run1") -ne "Original instructions") {
        throw "Expected one backup of the original Copilot instructions"
    }
    Write-Step "Agent instruction checks passed."
} finally {
    if (Test-Path -LiteralPath $testHome) {
        Remove-Item -LiteralPath $testHome -Recurse -Force
    }
}
