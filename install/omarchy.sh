#!/bin/bash

set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"

# Omarchy profile installer: adds only what Omarchy does not already ship, and
# uses Omarchy's own commands to do it. Omarchy keeps ownership of its shell,
# prompt, editor, terminal multiplexer, fonts, runtimes, and AI coding CLIs.

if ! is_omarchy; then
    echo "Omarchy not detected. Skipping Omarchy extras."
    exit 0
fi

# Extra CLIs on top of Omarchy's defaults. Omarchy already provides eza, fzf,
# zoxide, bat, fd, ripgrep, lazygit, btop, fastfetch, jq, starship, mise,
# Neovim, tmux, docker, and tldr (so no tealdeer, which conflicts with it).
# herdr and pi-coding-agent are OPR packages (usually preinstalled, kept here
# for parity). EXTRA_TOOLS="pkg1 pkg2" adds more.
OMARCHY_PACKAGES=(
    stow shellcheck git-delta direnv atuin bash-preexec
    just hyperfine glow yazi superfile
    bottom dust procs gping httpie miller xh age duf wakeonlan
    kubectl helm
    herdr pi-coding-agent
)
if [ -n "${EXTRA_TOOLS:-}" ]; then
    read -r -a extra_tools <<<"$EXTRA_TOOLS"
    OMARCHY_PACKAGES+=("${extra_tools[@]}")
fi

# Cache installed package names once to avoid a pacman process per package.
INSTALLED_PACKAGES="$(pacman -Qq 2>/dev/null || true)"

# Print the installed package that conflicts with a repository package, if
# any. pacman would otherwise ask to remove Omarchy's package and, under
# --noconfirm, abort the whole transaction. Only the first repository stanza
# is inspected (the one pacman will install), including wrapped lines.
installed_conflict() {
    local pkg_info="$1" conflict
    while IFS= read -r conflict; do
        conflict="${conflict%%[<>=]*}"
        if [ -n "$conflict" ] && [ "$conflict" != "None" ] && grep -Fxq -- "$conflict" <<<"$INSTALLED_PACKAGES"; then
            printf '%s\n' "$conflict"
            return 0
        fi
    done < <(awk '
        /^Repository[[:space:]]*:/ { if (seen++) exit }
        /^Conflicts With[[:space:]]*:/ {
            in_conflicts = 1
            sub(/^[^:]*:[[:space:]]*/, "")
            for (i = 1; i <= NF; i++) print $i
            next
        }
        in_conflicts && /^[[:space:]]+/ {
            for (i = 1; i <= NF; i++) print $i
            next
        }
        { in_conflicts = 0 }
    ' <<<"$pkg_info")
    return 1
}

INSTALL_PACKAGES=()
for pkg in "${OMARCHY_PACKAGES[@]}"; do
    if grep -Fxq -- "$pkg" <<<"$INSTALLED_PACKAGES"; then
        continue
    fi
    if ! pkg_info="$(LC_ALL=C pacman -Si -- "$pkg" 2>/dev/null)" || [ -z "$pkg_info" ]; then
        echo "Skipping $pkg (not available from pacman)."
    elif conflict="$(installed_conflict "$pkg_info")"; then
        echo "Skipping $pkg (conflicts with installed $conflict)."
    else
        INSTALL_PACKAGES+=("$pkg")
    fi
done
if [ "${#INSTALL_PACKAGES[@]}" -gt 0 ]; then
    echo "Installing extra packages: ${INSTALL_PACKAGES[*]}"
    pacman_install "${INSTALL_PACKAGES[@]}"
else
    echo "All extra packages already installed."
fi

# Language runtimes through Omarchy's dev-env installer (mise, latest
# versions). Node.js is an Omarchy default already. Rust comes from
# install/rust.sh because Omarchy's dev-env pipes an unverified rustup script.
# OMARCHY_DEV_ENVS="" skips this.
read -r -a dev_envs <<<"${OMARCHY_DEV_ENVS-go bun}"
for dev_env in "${dev_envs[@]}"; do
    if grep -q . < <(cd "$HOME" && mise ls --global --installed --no-header "$dev_env" 2>/dev/null); then
        echo "$dev_env already installed in mise."
    elif command -v omarchy >/dev/null 2>&1; then
        omarchy install dev-env "$dev_env"
    else
        echo "Skipping dev-env $dev_env (omarchy CLI not found)."
    fi
done

# AI coding CLIs through Omarchy's native installer (OPR packages rather than
# mise npm tools). OMARCHY_AI_CLIS="" skips this.
read -r -a ai_clis <<<"${OMARCHY_AI_CLIS-claude codex copilot}"
for ai_cli in "${ai_clis[@]}"; do
    if ! command -v omarchy >/dev/null 2>&1; then
        echo "Skipping AI CLI $ai_cli (omarchy CLI not found)."
    elif omarchy install ai cli --check "$ai_cli" >/dev/null 2>&1; then
        echo "AI CLI $ai_cli already installed."
    else
        omarchy install ai cli "$ai_cli"
    fi
done

# Personal npm CLIs (install/npm-globals.txt) as mise tools, as on other
# platforms.
mise_install_npm_tools npm-globals <"$SCRIPT_DIR/npm-globals.txt"

# ble.sh gives bash fish-style autosuggestions and syntax highlighting, which
# the zsh setup gets from zsh-autosuggestions and zsh-syntax-highlighting. It
# comes from the AUR, so it is opt-in. ~/.config/shell/personal.sh loads it
# when installed. It must be blesh-git (0.4): starship and atuin only hook into
# ble.sh 0.4+, and the AUR blesh package (0.3) breaks the prompt.
if is_true "${OMARCHY_BLESH:-0}"; then
    if grep -Fxq blesh-git <<<"$INSTALLED_PACKAGES"; then
        echo "ble.sh (blesh-git) already installed."
    elif ! command -v omarchy >/dev/null 2>&1; then
        echo "Skipping ble.sh (omarchy CLI not found; install AUR blesh-git manually)."
    elif ! omarchy pkg aur accessible; then
        echo "Skipping ble.sh (AUR is not currently accessible)." >&2
    else
        if grep -Fxq blesh <<<"$INSTALLED_PACKAGES"; then
            echo "Replacing ble.sh 0.3 (blesh) with blesh-git; starship and atuin need 0.4+..."
            omarchy pkg drop blesh
        fi
        echo "Installing ble.sh (blesh-git) from the AUR..."
        omarchy pkg aur add blesh-git
    fi
fi

echo "Omarchy extras installation complete."
