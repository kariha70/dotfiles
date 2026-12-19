#!/bin/bash

set -e
set -o pipefail

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=install/lib/helpers.sh
source "$DOTFILES_DIR/install/lib/helpers.sh"

source "$DOTFILES_DIR/install/lib/omarchy.sh"

DRY_RUN=0
UNINSTALL=0
for option in "$@"; do
    case "$option" in
        --dry-run) DRY_RUN=1 ;;
        --uninstall-omarchy) UNINSTALL=1; export DOTFILES_PROFILE=omarchy ;;
        *) echo "Usage: ./bootstrap.sh [--dry-run] [--uninstall-omarchy]" >&2; exit 2 ;;
    esac
done

# Installers run in this order. Each one decides for itself whether it applies
# to the current platform (macOS, Ubuntu, Arch, WSL). Skip one with
# SKIP_<STEP>=1; ONLY_STOW=1 skips them all.
INSTALL_STEPS=(
    MACOS:macos                   # Homebrew bundle (macOS)
    PACKAGES:packages             # apt/pacman base packages (Linux)
    GIT_PPA:git-ppa               # opt-in Git from ppa:git-core/ppa (GIT_FROM_PPA=1)
    GH:gh                         # GitHub CLI from GitHub's apt repository
    SSH:ssh                       # SSH server (native Linux)
    OHMYZSH:ohmyzsh               # Standalone Zsh plugins and Powerlevel10k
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
# eza, Neovim (LazyVim), tmux, fonts, Node.js, uv, and herdr/pi, all wired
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
STOW_DIRS=(bash git vim zsh tmux nvim ai)
OMARCHY_STOW_DIRS=(omarchy)

AGENT_FILES=(
    .agents/instructions.md .claude/CLAUDE.md .codex/AGENTS.md
    .copilot/copilot-instructions.md .gemini/AGENTS.md .config/opencode/AGENTS.md
)
AGENT_DIRS=(.config/opencode .agents .claude .codex .copilot .gemini)

# Paths that may exist as real files before the first stow; they are backed up.
# Add more with EXTRA_CONFLICT_FILES="path1 path2".
CONFLICT_FILES=(
    .bashrc .bash_aliases
    .config/shell/common.sh .config/shell/functions.sh
    .config/shell/aliases-common.sh .config/shell/ssh-theme.sh
    .config/shell/homebrew.sh .config/shell/mise-activate.sh
    .config/atuin/config.toml .config/ripgreprc
    .gitconfig .gitignore_global .config/git/dotfiles.gitconfig
    .vimrc .zshrc .zlogin .tmux.conf .config/nvim
    "${AGENT_FILES[@]}"
)
OMARCHY_CONFLICT_FILES=(
    .config/shell/personal.sh .config/shell/blesh.sh .config/shell/functions.sh
    .config/shell/aliases-common.sh .config/shell/ssh-theme.sh
    .config/starship/dotfiles.toml
    .config/atuin/config.toml .config/ripgreprc
    .config/git/dotfiles.gitconfig .config/git/ignore
    "${AGENT_FILES[@]}"
)

# Directories kept as real directories before stowing so GNU Stow links
# individual files instead of folding the directory into the repository.
REAL_CONFIG_DIRS=(.config/git .config/atuin .config/shell "${AGENT_DIRS[@]}")
OMARCHY_REAL_CONFIG_DIRS=(.config/git .config/shell .config/starship .config/atuin "${AGENT_DIRS[@]}")

if is_omarchy; then
    require_omarchy_config_home
    PROFILE="omarchy"
    PREVIOUS_DIRS=("${STOW_DIRS[@]}")
    PREVIOUS_FILES=("${CONFLICT_FILES[@]}")
    PREVIOUS_CONFIG_DIRS=("${REAL_CONFIG_DIRS[@]}")
    INSTALL_STEPS=("${OMARCHY_INSTALL_STEPS[@]}")
    CONFIG_STEPS=("${OMARCHY_CONFIG_STEPS[@]}")
    STOW_DIRS=("${OMARCHY_STOW_DIRS[@]}")
    CONFLICT_FILES=("${OMARCHY_CONFLICT_FILES[@]}")
    REAL_CONFIG_DIRS=("${OMARCHY_REAL_CONFIG_DIRS[@]}")
else
    PROFILE="default"
    PREVIOUS_DIRS=("${OMARCHY_STOW_DIRS[@]}")
    PREVIOUS_FILES=("${OMARCHY_CONFLICT_FILES[@]}")
    PREVIOUS_CONFIG_DIRS=("${OMARCHY_REAL_CONFIG_DIRS[@]}")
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
        if (( DRY_RUN )); then
            case "$name" in
                OMARCHY) bash "$script" --dry-run ;;
                OMARCHY_CONFIG) bash "$script" preview ;;
                RUST) echo "Would check rustup and the active Rust toolchain." ;;
                AZURE_CLI) echo "Would install azure-cli if az is missing." ;;
                MACOS_DEFAULTS)
                    if is_true "${APPLY_MACOS_DEFAULTS:-0}"; then
                        echo "Would run $script (APPLY_MACOS_DEFAULTS=1)."
                    else
                        echo "Would skip $script (APPLY_MACOS_DEFAULTS not set)."
                    fi ;;
                *) echo "Would run $script" ;;
            esac
        else
            bash "$script"
        fi
    fi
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
    local action="$PROFILE" flags=()
    if (( DRY_RUN )) || [[ ${1:-} == preflight ]]; then
        flags+=(--preview)
    elif (( ! UNINSTALL )); then
        ensure_stow
    fi
    if (( UNINSTALL )); then
        action=uninstall
    elif ! is_true "${SKIP_OMARCHY_CONFIG:-0}"; then
        flags+=(--hooks)
    fi
    command -v python3 >/dev/null || { echo "Python 3 is required to manage Stow backups." >&2; return 1; }
    python3 -B "$DOTFILES_DIR/install/lib/stow.py" "$action" "${flags[@]}" \
        --packages "${STOW_DIRS[@]}" --previous "${PREVIOUS_DIRS[@]}" \
        --files "${CONFLICT_FILES[@]}" --old-files "${PREVIOUS_FILES[@]}" \
        --dirs "${REAL_CONFIG_DIRS[@]}" --old-dirs "${PREVIOUS_CONFIG_DIRS[@]}"
}

if (( UNINSTALL )); then
    stow_configs
    exit 0
fi
if [[ $PROFILE == omarchy ]]; then
    omarchy_options
    omarchy_group development || export SKIP_RUST=1
    omarchy_group azure || export SKIP_AZURE_CLI=1
fi

# Catch conflicts before running any package or runtime installers. Recheck
# at Stow time in case an installer created a new configuration file.
if [[ $PROFILE == omarchy ]] && (( ! DRY_RUN )) && ! is_true "${SKIP_STOW:-0}" && ! is_true "${ONLY_STOW:-0}"; then
    stow_configs preflight >/dev/null
fi

if (( ! DRY_RUN )); then
    # Run apt/pacman index updates at most once per bootstrap.
    export APT_UPDATE_SENTINEL="${APT_UPDATE_SENTINEL:-/tmp/dotfiles_apt_updated_$$}"
    export PACMAN_UPDATE_SENTINEL="${PACMAN_UPDATE_SENTINEL:-/tmp/dotfiles_pacman_updated_$$}"
    rm -f "$APT_UPDATE_SENTINEL" "$PACMAN_UPDATE_SENTINEL" 2>/dev/null || true
    export DOTFILES_BOOTSTRAP=1
else
    echo "Dry run. No packages or configurations will be changed."
fi

echo "Bootstrapping dotfiles from $DOTFILES_DIR ($PROFILE profile)..."

if (( ! DRY_RUN )) && is_macos; then
    load_brew_shellenv || true
fi

for step in "${INSTALL_STEPS[@]}"; do
    step_name="${step%%:*}"
    run_step "$step_name" "${step#*:}"
    if (( ! DRY_RUN )) && is_macos && [ "$step_name" = "MACOS" ]; then
        load_brew_shellenv || true
    fi
done

# Shared VS Code Insiders user data directories (only when installed).
if (( ! DRY_RUN )) && command -v code-insiders >/dev/null 2>&1; then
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

if (( DRY_RUN )); then echo "Dry run complete."; else echo "Dotfiles bootstrap complete!"; fi
