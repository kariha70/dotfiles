# Maintenance recipes for the dotfiles repository.

set shell := ["bash", "-euo", "pipefail", "-c"]

# List available recipes.
default:
    @just --list

# Run ShellCheck across all shell scripts and shared shell layers.
lint:
    shellcheck bootstrap.sh install/*.sh install/lib/helpers.sh install/lib/releases.sh scripts/*.sh omarchy/.config/shell/personal.sh bash/.config/shell/*.sh

# Run all validation, parity, profile, and relocation tests.
test: lint
    bash scripts/check-version-pins.sh
    bash scripts/check-tool-parity.sh
    bash scripts/test-default-profile.sh
    bash scripts/test-omarchy-profile.sh
    bash scripts/test-stow-relocation.sh

# Restow configs and run post-stow config steps without running installers.
restow:
    ONLY_STOW=1 ./bootstrap.sh

# Run full bootstrap for the detected profile.
bootstrap:
    ./bootstrap.sh

# Refresh pinned versions and SHA256 checksums for Bash and PowerShell.
bump:
    bash scripts/bump-versions.sh
    bash scripts/check-version-pins.sh

# Compare installed tool versions against install/versions.env.
check-versions:
    bash scripts/check-installed-versions.sh
