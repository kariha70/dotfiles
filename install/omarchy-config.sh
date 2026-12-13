#!/bin/bash

set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"

# Omarchy profile: layer the stowed overlays (omarchy/ package) on top of
# Omarchy's own files instead of replacing them. Omarchy's ~/.bashrc and
# ~/.config/git/config stay in place and get one include each, so
# `omarchy refresh` and Omarchy updates keep working.

if ! is_omarchy; then
    echo "Omarchy not detected. Skipping Omarchy config integration."
    exit 0
fi

require_omarchy_config_home
python3 -B "$SCRIPT_DIR/lib/hooks.py" "${1:-install}"
if ! command -v delta >/dev/null 2>&1; then
    echo "Warning: dotfiles.gitconfig pages Git output through delta, which is not installed."
    echo "  Run 'omarchy pkg add git-delta' (or bash install/omarchy.sh)."
fi

if [[ ${1:-install} == install ]]; then echo "Omarchy config integration complete."; fi
