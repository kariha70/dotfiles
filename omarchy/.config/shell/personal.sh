# shellcheck shell=bash
# Personal bash layer for the Omarchy profile.
#
# Sourced at the end of Omarchy's ~/.bashrc (see install/omarchy-config.sh),
# after Omarchy's own defaults; machine-specific additions go in ~/.bashrc.
# Omarchy already sets up starship, mise, zoxide (cd), fzf key bindings, eza
# (ls/lt), bat (MANPAGER), EDITOR, and aliases such as g/gcm/t/n/ff, plus the
# ga/gd worktree functions. This file only adds what Omarchy lacks and never
# redefines those names.

[[ $- == *i* ]] || return 0

# --- Prompt ------------------------------------------------------------------

# Omarchy's rc has already run `starship init`, and starship reads
# STARSHIP_CONFIG on every prompt, so this swaps in the dotfiles prompt
# (~/.config/starship/dotfiles.toml) without touching Omarchy's
# ~/.config/starship.toml. Set DOTFILES_STARSHIP=0 to keep Omarchy's prompt.
_dotfiles_starship_config="$HOME/.config/starship/dotfiles.toml"
if [[ ${DOTFILES_STARSHIP:-1} == 0 ]]; then
    if [[ ${STARSHIP_CONFIG-} == "$_dotfiles_starship_config" ]]; then
        unset STARSHIP_CONFIG
    fi
elif [[ -z ${STARSHIP_CONFIG-} && -f $_dotfiles_starship_config ]]; then
    export STARSHIP_CONFIG="$_dotfiles_starship_config"
fi
unset _dotfiles_starship_config

# Load the optional editor after selecting the prompt, before Atuin.
if [[ ${DOTFILES_BLESH:-1} != 0 && -z ${BLE_VERSION-} && -f ~/.config/shell/blesh.sh ]]; then
    # shellcheck source=omarchy/.config/shell/blesh.sh
    source ~/.config/shell/blesh.sh
fi

# --- PATH --------------------------------------------------------------------

if [[ -f $HOME/.cargo/env ]]; then
    # shellcheck source=/dev/null
    . "$HOME/.cargo/env"
elif [[ -d $HOME/.cargo/bin && :$PATH: != *":$HOME/.cargo/bin:"* ]]; then
    export PATH="$HOME/.cargo/bin:$PATH"
fi

# --- fzf ---------------------------------------------------------------------

if command -v fd &>/dev/null; then
    export FZF_DEFAULT_COMMAND="fd --type f --hidden --follow --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi
if command -v bat &>/dev/null; then
    export FZF_CTRL_T_OPTS="--preview 'bat -n --color=always {}' --bind 'ctrl-/:change-preview-window(down|hidden|)'"
fi

# --- Functions ---------------------------------------------------------------

# y (yazi), extract, web_search/google/ddg, completion cache helpers, and the
# SSH terminal color wrapper, shared with the default profile.
# shellcheck source=bash/.config/shell/functions.sh
source "$HOME/.config/shell/functions.sh"
if [[ -f $HOME/.config/shell/ssh-theme.sh ]]; then
    # Keep Omarchy's SSH reconnect and terminal cleanup inside the tint.
    # Copy the function once, before the shared module defines its wrapper.
    if declare -F ssh >/dev/null && ! declare -F _dotfiles_ssh_run >/dev/null; then
        _dotfiles_native_ssh=$(declare -f ssh)
        eval "_dotfiles_omarchy_${_dotfiles_native_ssh}"
        unset _dotfiles_native_ssh
    fi
    # shellcheck source=bash/.config/shell/ssh-theme.sh
    source "$HOME/.config/shell/ssh-theme.sh"
fi

if [[ -z ${RIPGREP_CONFIG_PATH-} && -f $HOME/.config/ripgreprc ]]; then
    export RIPGREP_CONFIG_PATH="$HOME/.config/ripgreprc"
fi

# --- Tool hooks and completions ----------------------------------------------

if command -v direnv &>/dev/null; then
    _dotfiles_cached_completion direnv-hook direnv hook bash
fi

command -v kubectl &>/dev/null && _dotfiles_lazy_bash_completion kubectl kubectl completion bash
command -v helm &>/dev/null && _dotfiles_lazy_bash_completion helm helm completion bash
command -v gh &>/dev/null && _dotfiles_lazy_bash_completion gh gh completion -s bash

# --- Aliases -----------------------------------------------------------------

# Non-conflicting aliases shared with the default profile
# (bash/.config/shell/aliases-common.sh).
if [[ -f $HOME/.config/shell/aliases-common.sh ]]; then
    # shellcheck source=bash/.config/shell/aliases-common.sh
    source "$HOME/.config/shell/aliases-common.sh"
fi

if command -v kubectl &>/dev/null; then
    alias k='kubectl'
    if declare -F __start_kubectl >/dev/null; then
        complete -o default -F __start_kubectl k 2>/dev/null
    elif declare -F _completion_loader >/dev/null; then
        _dotfiles_complete_k() {
            if ! declare -F __start_kubectl >/dev/null; then
                _completion_loader kubectl 2>/dev/null || return
            fi
            complete -o default -F __start_kubectl k
            __start_kubectl "$@"
        }
        complete -o default -F _dotfiles_complete_k k 2>/dev/null
    fi
fi

# --- History -----------------------------------------------------------------

# atuin replaces Ctrl-R (and Up) with its synced history search. In plain bash
# it needs bash-preexec; ble.sh provides the same hooks itself.
if command -v atuin &>/dev/null; then
    if [[ -z ${BLE_VERSION-} && -f /usr/share/bash-preexec/bash-preexec.sh ]]; then
        # shellcheck source=/dev/null
        source /usr/share/bash-preexec/bash-preexec.sh
    fi
    if [[ -n ${BLE_VERSION-}${bash_preexec_imported-}${__bp_imported-} ]]; then
        # Atuin's generated bash init depends on ATUIN_NOBIND; bypass the cache
        # whenever that variable is set so bindings stay accurate without
        # poisoning cached init for normal shells.
        if [[ -n ${ATUIN_NOBIND+x} ]]; then
            eval "$(atuin init bash)"
        else
            _dotfiles_cached_completion atuin-init atuin init bash
        fi
    fi
fi

# Machine-specific untracked overrides (tokens, work aliases, env vars).
if [[ -f $HOME/.config/shell/local.sh ]]; then
    # shellcheck source=/dev/null
    source "$HOME/.config/shell/local.sh"
fi

if [[ ${_dotfiles_ble_attach-} == 1 ]]; then
    unset _dotfiles_ble_attach
    ble-attach
fi
