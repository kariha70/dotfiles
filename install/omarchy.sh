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

source "$SCRIPT_DIR/lib/omarchy.sh"
require_omarchy_config_home
omarchy_options
preview=0
case "${1:-}" in
    --dry-run) preview=1 ;;
    "") ;;
    *) echo "Usage: bash install/omarchy.sh [--dry-run]" >&2; exit 2 ;;
esac
for cmd in omarchy pacman; do
    command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

# Required by Stow and the shared Git pager. Extras are best effort when
# absent from the configured repositories or in conflict with a base package.
OMARCHY_PACKAGES=(stow git-delta)
if omarchy_group terminal; then
    OMARCHY_PACKAGES+=(
        atuin bash-preexec hyperfine glow yazi superfile
        bottom dust procs gping httpie miller xh age duf wakeonlan
    )
fi
omarchy_group development && OMARCHY_PACKAGES+=(shellcheck direnv just)
omarchy_group kubernetes && OMARCHY_PACKAGES+=(kubectl helm)
omarchy_group ai && OMARCHY_PACKAGES+=(herdr pi-coding-agent)
read -r -a extra_tools <<<"${EXTRA_TOOLS:-}"
for pkg in "${extra_tools[@]}"; do
    append_unique OMARCHY_PACKAGES "$pkg"
done

if ! INSTALLED_PACKAGES="$(pacman -Qq)"; then
    echo "Failed to query installed packages. Check the pacman database." >&2
    exit 1
fi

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
present=()
unavailable=()
conflicts=()
required_missing=()
for pkg in "${OMARCHY_PACKAGES[@]}"; do
    if grep -Fxq -- "$pkg" <<<"$INSTALLED_PACKAGES"; then
        present+=("$pkg")
        continue
    fi
    if ! pkg_info="$(LC_ALL=C pacman -Si -- "$pkg" 2>/dev/null)" || [ -z "$pkg_info" ]; then
        unavailable+=("$pkg")
    elif conflict="$(installed_conflict "$pkg_info")"; then
        echo "Skipping $pkg (conflicts with installed $conflict)."
        conflicts+=("$pkg")
    else
        INSTALL_PACKAGES+=("$pkg")
        continue
    fi
    case "$pkg" in stow|git-delta) required_missing+=("$pkg") ;; esac
done

printf 'Omarchy packages: %d present, %d to install, %d unavailable, %d conflicting.\n' \
    "${#present[@]}" "${#INSTALL_PACKAGES[@]}" "${#unavailable[@]}" "${#conflicts[@]}"
if (( ${#unavailable[@]} )); then echo "Unavailable: ${unavailable[*]}" >&2; fi
if (( ${#conflicts[@]} )); then echo "Conflicting: ${conflicts[*]}" >&2; fi
if (( ${#required_missing[@]} )); then
    echo "Cannot install required packages: ${required_missing[*]}" >&2
    exit 1
fi
if (( ${#INSTALL_PACKAGES[@]} )); then
    echo "Packages to install: ${INSTALL_PACKAGES[*]}"
    if (( ! preview )); then pacman_install "${INSTALL_PACKAGES[@]}"; fi
fi

# An existing global pin may be missing on a new machine. A bare mise
# install honors it, whereas Omarchy's dev-env would select latest.
install_runtime() {
    local tool="$1" state
    if (( preview )); then
        echo "Would ensure $tool via mise (configured version) or omarchy install dev-env $tool."
        return
    fi
    if ! state="$(cd "$HOME" && mise ls --global --json "$tool" | jq -er '
        if type != "array" then error("unexpected mise response")
        elif length == 0 then "new"
        elif all(.[]; .installed == true) then "installed"
        else "missing" end')"; then
        echo "Cannot read global mise configuration for $tool." >&2
        return 1
    fi
    case "$state" in
        installed) echo "$tool already installed in mise." ;;
        missing) (cd "$HOME" && mise install "$tool") ;;
        new) (cd "$HOME" && omarchy install dev-env "$tool") ;;
        *) echo "Unexpected mise state for $tool." >&2; return 1 ;;
    esac
}

if omarchy_group development; then
    if ! command -v gh >/dev/null && ! is_true "${SKIP_GH:-0}"; then
        echo "GitHub CLI: install curated github-cli."
        if (( ! preview )); then
            pacman_install github-cli
            command -v gh >/dev/null || { echo "gh missing after installation." >&2; exit 1; }
        fi
    fi
    for tool in "${OMARCHY_RUNTIMES[@]}"; do install_runtime "$tool"; done
    if (( preview )); then
        echo "Would sync personal mise tools from install/npm-globals.txt."
    else
        mise_install_npm_tools npm-globals <"$SCRIPT_DIR/npm-globals.txt"
    fi
fi

if omarchy_group ai; then
    for ai_cli in "${OMARCHY_AGENTS[@]}"; do
        if omarchy install ai cli --check "$ai_cli" >/dev/null 2>&1; then
            echo "AI CLI $ai_cli already installed."
        elif (( preview )); then
            echo "Would install AI CLI $ai_cli."
        else
            omarchy install ai cli "$ai_cli"
        fi
    done
fi

# Never drop the old editor before a replacement has built successfully.
# Let the package manager handle conflicts as part of the install transaction.
if is_true "${OMARCHY_BLESH:-0}"; then
    if grep -Fxq blesh-git <<<"$INSTALLED_PACKAGES"; then
        echo "ble.sh (blesh-git) already installed."
    elif (( preview )); then
        echo "Would install blesh-git from the AUR if available."
    elif ! omarchy pkg aur accessible; then
        echo "Skipping ble.sh (AUR is not currently accessible)." >&2
    elif ! omarchy pkg aur add blesh-git; then
        echo "ble.sh replacement failed. Check the AUR build and package conflicts." >&2
        exit 1
    fi
fi

if (( ! preview )); then
    echo "Omarchy extras complete. Installed ${#INSTALL_PACKAGES[@]} repository packages; skipped ${#unavailable[@]} unavailable and ${#conflicts[@]} conflicting."
fi
