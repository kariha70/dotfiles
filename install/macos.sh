#!/bin/bash

set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"

MINIMUM_NEOVIM_VERSION="0.11.2"
MACOS_GUI_CASKS="ghostty visual-studio-code@insiders zed"

KUBECTL_PATH="/usr/local/bin/kubectl"
KUBECTL_BACKUP=""
HOMEBREW_INSTALLER_TMP=""

cleanup() {
    restore_docker_kubectl
    if [ -n "$HOMEBREW_INSTALLER_TMP" ]; then
        rm -f "$HOMEBREW_INSTALLER_TMP"
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

backup_docker_kubectl() {
    local target brew_prefix
    brew_prefix="$(brew --prefix 2>/dev/null || true)"
    # Only Intel Homebrew (/usr/local) collides with Docker Desktop's /usr/local/bin/kubectl.
    if [ "$brew_prefix" != "/usr/local" ]; then
        return 0
    fi
    if [ -L "$KUBECTL_PATH" ]; then
        target="$(readlink "$KUBECTL_PATH")"
        case "$target" in
            *"/Applications/Docker.app/Contents/Resources/bin/kubectl")
                KUBECTL_BACKUP="$(mktemp "${TMPDIR:-/tmp}/kubectl.docker.XXXXXX")"
                if mv "$KUBECTL_PATH" "$KUBECTL_BACKUP"; then
                    echo "Temporarily moved Docker-managed kubectl symlink from $KUBECTL_PATH."
                else
                    rm -f "$KUBECTL_BACKUP"
                    KUBECTL_BACKUP=""
                    echo "Could not move existing $KUBECTL_PATH; continuing without automatic kubectl conflict recovery."
                fi
                ;;
        esac
    fi
}

restore_docker_kubectl() {
    local backup="$KUBECTL_BACKUP"
    if [ -z "$backup" ]; then
        return 0
    fi
    KUBECTL_BACKUP=""

    if [ -e "$KUBECTL_PATH" ]; then
        rm -f "$backup"
        echo "Keeping Homebrew kubectl symlink at $KUBECTL_PATH."
    elif mv "$backup" "$KUBECTL_PATH"; then
        echo "Restored existing Docker kubectl symlink at $KUBECTL_PATH."
    else
        echo "Could not restore Docker kubectl symlink; backup remains at $backup."
    fi
}

if ! is_macos; then
    echo "Not running on macOS. Skipping macOS package setup."
    exit 0
fi


install_homebrew_if_missing() {
    local installer_ref installer_url installer_sha

    if command -v brew >/dev/null 2>&1; then
        return 0
    fi

    source_versions "$SCRIPT_DIR"

    installer_ref="${HOMEBREW_INSTALL_REF:-}"
    if [ -z "${HOMEBREW_INSTALLER_URL:-}" ] && [ -z "$installer_ref" ]; then
        echo "Missing pinned ref HOMEBREW_INSTALL_REF. Run scripts/bump-versions.sh to refresh install/versions.env."
        exit 1
    fi
    installer_url="${HOMEBREW_INSTALLER_URL:-https://raw.githubusercontent.com/Homebrew/install/${installer_ref}/install.sh}"
    installer_sha="${HOMEBREW_INSTALLER_SHA256:-}"
    if [ -z "$installer_sha" ]; then
        echo "Missing checksum for Homebrew installer. Run scripts/bump-versions.sh to refresh install/versions.env."
        exit 1
    fi

    if ! command -v curl >/dev/null 2>&1; then
        echo "curl is required to install Homebrew."
        exit 1
    fi

    HOMEBREW_INSTALLER_TMP="$(mktemp "${TMPDIR:-/tmp}/homebrew-install.XXXXXX")"
    echo "Homebrew not found. Installing Homebrew..."
    download_and_verify "$installer_url" "$HOMEBREW_INSTALLER_TMP" "$installer_sha" "Homebrew installer"

    if [ -t 0 ]; then
        /bin/bash "$HOMEBREW_INSTALLER_TMP"
    else
        NONINTERACTIVE=1 /bin/bash "$HOMEBREW_INSTALLER_TMP"
    fi
    rm -f "$HOMEBREW_INSTALLER_TMP"
    HOMEBREW_INSTALLER_TMP=""
}

load_brew_shellenv || true
install_homebrew_if_missing
if ! command -v brew >/dev/null 2>&1; then
    load_brew_shellenv || true
fi

if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew installation completed but brew is still not available in PATH."
    echo "Open a new shell and rerun ./bootstrap.sh."
    exit 1
fi

BREWFILE_PATH="${BREWFILE_PATH:-$SCRIPT_DIR/Brewfile}"
if [ ! -f "$BREWFILE_PATH" ]; then
    echo "Brewfile not found at $BREWFILE_PATH"
    exit 1
fi

BREW_UPDATE_STAMP_DIR="${HOME}/.cache/dotfiles"
BREW_UPDATE_STAMP_PATH="${BREW_UPDATE_STAMP_DIR}/homebrew-update.stamp"
BREW_UPDATE_MAX_AGE_SECONDS="${BREW_UPDATE_MAX_AGE_SECONDS:-86400}"

should_update_brew() {
    local now last_update age

    if is_true "${BREW_UPDATE:-0}"; then
        return 0
    fi
    if is_true "${BREW_SKIP_UPDATE:-0}"; then
        return 1
    fi
    if [ ! -f "$BREW_UPDATE_STAMP_PATH" ]; then
        return 0
    fi
    if ! last_update="$(stat -f '%m' "$BREW_UPDATE_STAMP_PATH" 2>/dev/null)"; then
        return 0
    fi
    now="$(date +%s)"
    age=$((now - last_update))
    [ "$age" -ge "$BREW_UPDATE_MAX_AGE_SECONDS" ]
}

run_brew() {
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ENV_HINTS=1 brew "$@"
}

ensure_neovim_minimum_version() {
    local current_version installed_version

    if ! command -v nvim >/dev/null 2>&1; then
        echo "Neovim is not available after brew bundle."
        exit 1
    fi

    current_version="$(normalize_version "$(command_version nvim)")"
    if version_at_least "$current_version" "$MINIMUM_NEOVIM_VERSION"; then
        echo "Neovim ${current_version} already satisfies minimum version (${MINIMUM_NEOVIM_VERSION})."
        return 0
    fi

    echo "Neovim ${current_version} is below minimum ${MINIMUM_NEOVIM_VERSION}. Upgrading with Homebrew."
    run_brew upgrade neovim

    installed_version="$(normalize_version "$(command_version nvim)")"
    if ! version_at_least "$installed_version" "$MINIMUM_NEOVIM_VERSION"; then
        echo "Neovim upgrade failed; installed version ${installed_version} is below ${MINIMUM_NEOVIM_VERSION}."
        exit 1
    fi

    echo "Neovim upgraded to ${installed_version}."
}

echo "Updating Homebrew..."
if should_update_brew; then
    run_brew update
    mkdir -p "$BREW_UPDATE_STAMP_DIR"
    touch "$BREW_UPDATE_STAMP_PATH"
else
    echo "Skipping Homebrew update (fresh cache). Set BREW_UPDATE=1 to force."
fi

echo "Installing macOS packages from Brewfile..."
BREW_BUNDLE_ARGS=(--file "$BREWFILE_PATH")
if is_true "${UPGRADE_PACKAGES:-0}"; then
    echo "UPGRADE_PACKAGES set. Upgrading outdated Brewfile packages."
else
    BREW_BUNDLE_ARGS+=(--no-upgrade)
fi

if is_true "${SKIP_MACOS_GUI_APPS:-0}"; then
    echo "SKIP_MACOS_GUI_APPS set. Skipping macOS GUI casks ($MACOS_GUI_CASKS)."
    export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+${HOMEBREW_BUNDLE_CASK_SKIP} }${MACOS_GUI_CASKS}"
fi

backup_docker_kubectl
if ! run_brew bundle "${BREW_BUNDLE_ARGS[@]}"; then
    restore_docker_kubectl
    echo "Homebrew bundle failed. If this is a kubectl conflict, run:"
    echo "  brew link --overwrite kubernetes-cli"
    exit 1
fi
restore_docker_kubectl
ensure_neovim_minimum_version

if is_true "${BREW_CLEANUP:-0}"; then
    echo "Cleaning packages not listed in Brewfile..."
    run_brew bundle cleanup --file "$BREWFILE_PATH" --force
fi

echo "macOS package installation complete."
