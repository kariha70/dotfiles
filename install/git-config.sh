#!/bin/bash

set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"

if is_macos; then
    load_brew_shellenv || true
fi

# Machine-specific Git settings live in ~/.gitconfig.local, which the stowed
# ~/.config/git/dotfiles.gitconfig includes in every profile.
GIT_LOCAL="$HOME/.gitconfig.local"
if is_omarchy; then
    require_omarchy_config_home
    if [[ -L $GIT_LOCAL ]]; then
        echo "Warning: leaving symlinked $GIT_LOCAL untouched." >&2
        exit 0
    fi
    if [[ -e $GIT_LOCAL ]]; then
        git config --file "$GIT_LOCAL" --no-includes --list >/dev/null
    fi
fi

# Set a key in ~/.gitconfig.local, replacing any existing values.
set_local_git() {
    git config --file "$GIT_LOCAL" --replace-all "$1" "$2"
}

# Commit signing through the 1Password SSH agent.
if is_true "${SKIP_GIT_SIGNING:-0}"; then
    echo "Skipping Git commit signing (via SKIP_GIT_SIGNING)."
else
    if is_macos; then
        OP_SSH_SIGN="/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
        if [ ! -x "$OP_SSH_SIGN" ] && [ -x "$HOME/Applications/1Password.app/Contents/MacOS/op-ssh-sign" ]; then
            OP_SSH_SIGN="$HOME/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
        fi
    else
        OP_SSH_SIGN="/opt/1Password/op-ssh-sign"
    fi
    if [ -x "$OP_SSH_SIGN" ]; then
        echo "Configuring Git SSH commit signing via 1Password..."
        set_local_git gpg.format ssh
        set_local_git gpg.ssh.program "$OP_SSH_SIGN"
        set_local_git commit.gpgsign true
    else
        echo "1Password SSH signer not found at $OP_SSH_SIGN; skipping Git signing config."
    fi
fi

# HTTPS credentials for GitHub, Gist, and any additional gh-authenticated hosts.
if is_true "${SKIP_GIT_CREDENTIALS:-0}"; then
    echo "Skipping GitHub credential helper (via SKIP_GIT_CREDENTIALS)."
elif command -v gh >/dev/null 2>&1; then
    if grep -q 'gh auth git-credential' < <(git config --file "$GIT_LOCAL" --get-all 'credential.https://github.com.helper' 2>/dev/null); then
        echo "GitHub credential helper already configured in $GIT_LOCAL."
        GIT_CONFIG_GLOBAL="$GIT_LOCAL" gh auth setup-git >/dev/null 2>&1 || true
    elif grep -q 'gh auth git-credential' < <(git config --global --includes --get-all 'credential.https://github.com.helper' 2>/dev/null); then
        # Omarchy's ~/.config/git/config sets this up already (via `gh auth setup-git`).
        echo "GitHub credential helper already configured globally; leaving it as is."
    else
        echo "Configuring the GitHub CLI as Git credential helper..."
        set_local_git 'credential.https://github.com.helper' '!gh auth git-credential'
        set_local_git 'credential.https://gist.github.com.helper' '!gh auth git-credential'
        GIT_CONFIG_GLOBAL="$GIT_LOCAL" gh auth setup-git >/dev/null 2>&1 || true
    fi
else
    echo "GitHub CLI (gh) not found; skipping GitHub credential helper config."
fi
