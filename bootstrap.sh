#!/bin/bash

set -e
set -o pipefail

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=install/lib/helpers.sh
source "$DOTFILES_DIR/install/lib/helpers.sh"

# Run apt/pacman index updates at most once per bootstrap.
export APT_UPDATE_SENTINEL="${APT_UPDATE_SENTINEL:-/tmp/dotfiles_apt_updated_$$}"
export PACMAN_UPDATE_SENTINEL="${PACMAN_UPDATE_SENTINEL:-/tmp/dotfiles_pacman_updated_$$}"
rm -f "$APT_UPDATE_SENTINEL" "$PACMAN_UPDATE_SENTINEL" 2>/dev/null || true
export DOTFILES_BOOTSTRAP=1

# Installers run in this order. Each one decides for itself whether it applies
# to the current platform (macOS, Ubuntu, Arch, WSL). Skip one with
# SKIP_<STEP>=1; ONLY_STOW=1 skips them all.
INSTALL_STEPS=(
    MACOS:macos                   # Homebrew bundle (macOS)
    PACKAGES:packages             # apt/pacman base packages (Linux)
    GIT_PPA:git-ppa               # opt-in Git from ppa:git-core/ppa (GIT_FROM_PPA=1)
    GH:gh                         # GitHub CLI from GitHub's apt repository
    SSH:ssh                       # SSH server (native Linux)
    OHMYZSH:ohmyzsh               # Oh My Zsh, plugins, Powerlevel10k
    FONTS:fonts                   # MesloLGS NF
    MISE:mise                     # mise with Node.js, Go, and global npm CLIs
    BUN:bun
    RELEASE_TOOLS:release-tools   # pinned CLI releases (install/lib/releases.sh)
    TMUX:tmux                     # pinned tmux source build
    NEOVIM:neovim
    EZA:eza
    UV:uv
    AZURE_CLI:azure-cli
    AI_TOOLS:ai-tools             # Herdr, Codex, Claude Code, Copilot, Pi
    RUST:rust
    WSL:wsl                       # WSL integration
    MACOS_DEFAULTS:macos-defaults # opt-in (APPLY_MACOS_DEFAULTS=1)
)

# Omarchy (omarchy.org) already ships bash with starship, mise, zoxide, fzf,
# eza, Neovim (LazyVim), tmux, fonts, gh, Node.js, uv, and herdr/pi, all wired
# into its theme system. On Omarchy only the extras run (including on-demand AI
# CLIs via `omarchy install ai cli`), and configs are layered on top of
# Omarchy's own files instead of replacing them.
# DOTFILES_PROFILE=default forces the full profile; =omarchy forces this one.
OMARCHY_INSTALL_STEPS=(
    OMARCHY:omarchy               # extra CLIs, Go/Bun, AI CLIs, npm globals, opt-in ble.sh
    RUST:rust                     # rustup via omarchy pkg add (verified, unlike curl | sh)
    AZURE_CLI:azure-cli
)

# After stowing, these adjust local configuration. They run even with
# ONLY_STOW; skip one with SKIP_<STEP>=1.
CONFIG_STEPS=(
    GIT_CONFIG:git-config         # signing and credentials in ~/.gitconfig.local
    SHELL:default-shell           # zsh as the login shell
)
OMARCHY_CONFIG_STEPS=(
    GIT_CONFIG:git-config
    OMARCHY_CONFIG:omarchy-config # one include each in Omarchy's ~/.bashrc and git config; bash stays the login shell
)

# Configuration packages stowed into $HOME.
STOW_DIRS=(bash git vim zsh tmux nvim)
OMARCHY_STOW_DIRS=(omarchy)

# Paths that may exist as real files before the first stow; they are backed up.
# Add more with EXTRA_CONFLICT_FILES="path1 path2".
CONFLICT_FILES=(
    .bashrc .bash_aliases
    .config/shell/common.sh .config/shell/functions.sh
    .config/shell/aliases-common.sh .config/shell/ssh-theme.sh
    .config/shell/mise-activate.sh
    .config/atuin/config.toml .config/ripgreprc
    .gitconfig .gitignore_global .config/git/dotfiles.gitconfig
    .vimrc .zshrc .zlogin .tmux.conf .config/nvim
)
OMARCHY_CONFLICT_FILES=(
    .config/shell/personal.sh .config/shell/functions.sh
    .config/shell/aliases-common.sh .config/shell/ssh-theme.sh
    .config/starship/dotfiles.toml
    .config/atuin/config.toml .config/ripgreprc
    .config/git/dotfiles.gitconfig .config/git/ignore
)

# Directories kept as real directories before stowing so GNU Stow links
# individual files instead of folding the directory into the repository.
REAL_CONFIG_DIRS=(.config/git .config/atuin .config/shell)
OMARCHY_REAL_CONFIG_DIRS=(.config/git .config/shell .config/starship .config/atuin)

if is_omarchy; then
    PROFILE="omarchy"
    INSTALL_STEPS=("${OMARCHY_INSTALL_STEPS[@]}")
    CONFIG_STEPS=("${OMARCHY_CONFIG_STEPS[@]}")
    STOW_DIRS=("${OMARCHY_STOW_DIRS[@]}")
    CONFLICT_FILES=("${OMARCHY_CONFLICT_FILES[@]}")
    REAL_CONFIG_DIRS=("${OMARCHY_REAL_CONFIG_DIRS[@]}")
else
    PROFILE="default"
fi

# run_step <NAME> <script> [config]: config steps also run with ONLY_STOW.
run_step() {
    local name="$1" script="$DOTFILES_DIR/install/$2.sh" skip_var="SKIP_$1" kind="${3:-install}"
    if [ "$kind" = install ] && is_true "${ONLY_STOW:-0}"; then
        echo "ONLY_STOW set. Skipping $name."
    elif is_true "${!skip_var:-0}"; then
        echo "Skipping $name (via $skip_var)."
    else
        echo "==> $name"
        bash "$script"
    fi
}

# Return 0 when a dangling link points at a stow package path, e.g. after the
# repository moved.
is_stale_stow_link() {
    local target="$1" relative_path="$2" link_target package
    link_target="$(readlink "$target")" || return 1
    for package in "${STOW_DIRS[@]}"; do
        if [ -e "$DOTFILES_DIR/$package/$relative_path" ]; then
            case "/$link_target" in
                *"/$package/$relative_path") return 0 ;;
            esac
        fi
    done
    return 1
}

# Return 0 when a live directory symlink is a folded stow link into this repo.
is_folded_stow_dir() {
    local target="$1" relative_path="$2" package
    for package in "${STOW_DIRS[@]}"; do
        if [ -d "$DOTFILES_DIR/$package/$relative_path" ] && [ "$target" -ef "$DOTFILES_DIR/$package/$relative_path" ]; then
            return 0
        fi
    done
    return 1
}

ensure_stow() {
    command -v stow >/dev/null 2>&1 && return 0
    if is_true "${AUTO_INSTALL_STOW:-1}"; then
        echo "GNU Stow not found; installing stow..."
        if is_macos && load_brew_shellenv; then
            brew install stow || true
        elif command -v pacman >/dev/null 2>&1; then
            pacman_install stow || true
        elif command -v apt-get >/dev/null 2>&1; then
            apt_update_once && sudo apt-get install -y --no-install-recommends stow || true
        fi
    fi
    if ! command -v stow >/dev/null 2>&1; then
        if is_omarchy; then
            echo "GNU Stow is not installed. Run 'omarchy pkg add stow' (or './bootstrap.sh' without ONLY_STOW) first." >&2
        else
            echo "GNU Stow is not installed. Install 'stow' (or run './bootstrap.sh' without ONLY_STOW) first." >&2
        fi
        return 1
    fi
}

stow_configs() {
    local dir file target timestamp extra_files=()
    ensure_stow || return 1

    timestamp="$(date +%Y%m%d_%H%M%S)"
    if [ -n "${EXTRA_CONFLICT_FILES:-}" ]; then
        read -r -a extra_files <<<"$EXTRA_CONFLICT_FILES"
    fi

    echo "Checking for existing config files..."
    for dir in "${REAL_CONFIG_DIRS[@]}"; do
        target="$HOME/$dir"
        if [ -L "$target" ] && [ ! -e "$target" ] && is_stale_stow_link "$target" "$dir"; then
            echo "  Removing stale symlink $dir -> $(readlink "$target")"
            rm -- "$target"
        elif [ -L "$target" ] && is_folded_stow_dir "$target" "$dir"; then
            echo "  Unfolding directory symlink $dir"
            rm -- "$target"
        fi
    done

    for file in "${CONFLICT_FILES[@]}" "${extra_files[@]}"; do
        target="$HOME/$file"
        if [ -L "$target" ] && [ ! -e "$target" ] && is_stale_stow_link "$target" "$file"; then
            echo "  Removing stale symlink $file -> $(readlink "$target")"
            rm -- "$target"
        elif [ -e "$target" ] && [ ! -L "$target" ] && [ ! -L "$(dirname "$target")" ]; then
            echo "  Backing up existing $file to $target.backup.$timestamp"
            mv "$target" "$target.backup.$timestamp"
        fi
    done

    # Keep shared ~/.config subdirectories real: stow would otherwise fold
    # them into links to the repository, and anything written there would land
    # in git.
    for dir in "${REAL_CONFIG_DIRS[@]}"; do
        mkdir -p "$HOME/$dir"
    done

    echo "Stowing configurations..."
    stow -v -R -t "$HOME" -d "$DOTFILES_DIR" "${STOW_DIRS[@]}"
}

echo "Bootstrapping dotfiles from $DOTFILES_DIR ($PROFILE profile)..."

for step in "${INSTALL_STEPS[@]}"; do
    run_step "${step%%:*}" "${step#*:}"
done

# Shared VS Code Insiders user data directories (only when installed).
if command -v code-insiders >/dev/null 2>&1; then
    mkdir -p "$HOME/.code-data/kariha70" "$HOME/.code-data/michag"
fi

if is_true "${SKIP_STOW:-0}"; then
    echo "Skipping stow (via SKIP_STOW)."
else
    stow_configs
fi

for step in "${CONFIG_STEPS[@]}"; do
    run_step "${step%%:*}" "${step#*:}" config
done

echo "Dotfiles bootstrap complete!"
