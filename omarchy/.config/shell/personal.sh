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

# ble.sh (opt-in: OMARCHY_BLESH=1 ./bootstrap.sh) adds fish-style
# autosuggestions and syntax highlighting, like zsh-autosuggestions and
# zsh-syntax-highlighting. Attached at the end of this file. Set
# DOTFILES_BLESH=0 to start a shell without it.
#
# Only ble.sh 0.4+ (AUR blesh-git) is loaded: starship and atuin integrate with
# 0.4 only, and with the 0.3 release (AUR blesh) the prompt falls back to
# bash's default "[user@host dir]$".
if [[ ${DOTFILES_BLESH:-1} != 0 && -z ${BLE_VERSION-} && -f /usr/share/blesh/ble.sh ]]; then
    # 0.4 records it as "  _ble_init_version=0.4.0-...", 0.3 as "BLE_VERSION=0.3.4+...".
    _dotfiles_ble_version=""
    _dotfiles_ble_major=0
    _dotfiles_ble_minor=0
    while IFS= read -r _dotfiles_line; do
        if [[ $_dotfiles_line =~ ^[[:space:]]*(_ble_init_version|BLE_VERSION)=([0-9]+)\.([0-9]+) ]]; then
            _dotfiles_ble_major="${BASH_REMATCH[2]}"
            _dotfiles_ble_minor="${BASH_REMATCH[3]}"
            _dotfiles_ble_version="${_dotfiles_ble_major}.${_dotfiles_ble_minor}"
            break
        fi
    done </usr/share/blesh/ble.sh
    if [[ -n $_dotfiles_ble_version ]] && (( _dotfiles_ble_major > 0 || _dotfiles_ble_minor >= 4 )); then
        # shellcheck source=/dev/null
        source /usr/share/blesh/ble.sh --attach=none
    else
        echo "personal.sh: skipping ble.sh ${_dotfiles_ble_version:-?} (needs 0.4+; replace AUR blesh with blesh-git)" >&2
    fi
    unset _dotfiles_ble_version _dotfiles_ble_major _dotfiles_ble_minor _dotfiles_line
fi

# --- Prompt ------------------------------------------------------------------

# Omarchy's rc has already run `starship init`, and starship reads
# STARSHIP_CONFIG on every prompt, so this swaps in the dotfiles prompt
# (~/.config/starship/dotfiles.toml) without touching Omarchy's
# ~/.config/starship.toml. Set DOTFILES_STARSHIP=0 to keep Omarchy's prompt.
_dotfiles_starship_config="${XDG_CONFIG_HOME:-$HOME/.config}/starship/dotfiles.toml"
if [[ ${DOTFILES_STARSHIP:-1} == 0 ]]; then
    if [[ ${STARSHIP_CONFIG-} == "$_dotfiles_starship_config" ]]; then
        unset STARSHIP_CONFIG
    fi
elif [[ -z ${STARSHIP_CONFIG-} && -f $_dotfiles_starship_config ]]; then
    export STARSHIP_CONFIG="$_dotfiles_starship_config"
fi
unset _dotfiles_starship_config

# Omarchy ran `starship init` before ble.sh was loaded, so starship hooked
# PROMPT_COMMAND and PS0. Drop those hooks and init again so starship uses
# ble.sh's own hooks (accurate exit codes and command timing).
if [[ -n ${BLE_VERSION-} ]] && declare -F starship_precmd >/dev/null; then
    _dotfiles_pc=()
    for _dotfiles_cmd in ${STARSHIP_PROMPT_COMMAND:+"$STARSHIP_PROMPT_COMMAND"} "${PROMPT_COMMAND[@]}"; do
        [[ $_dotfiles_cmd == starship_precmd ]] || _dotfiles_pc+=("$_dotfiles_cmd")
    done
    PROMPT_COMMAND=("${_dotfiles_pc[@]}")
    # shellcheck disable=SC2016 # literal starship PS0 prefix
    PS0="${PS0#'${STARSHIP_START_TIME:'*',0)):0}'}"
    unset STARSHIP_PROMPT_COMMAND _dotfiles_pc _dotfiles_cmd
    eval "$(starship init bash --print-full-init)"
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

# y (yazi), extract, web_search/google/ddg, and the completion cache helper,
# shared with the default profile (bash/.config/shell/functions.sh).
# shellcheck source=bash/.config/shell/functions.sh
source "${XDG_CONFIG_HOME:-$HOME/.config}/shell/functions.sh"

# --- Tool hooks and completions ----------------------------------------------

if command -v direnv &>/dev/null; then
    _dotfiles_cached_completion direnv-hook direnv hook bash
fi

command -v kubectl &>/dev/null && _dotfiles_lazy_bash_completion kubectl kubectl completion bash
command -v helm &>/dev/null && _dotfiles_lazy_bash_completion helm helm completion bash
command -v gh &>/dev/null && _dotfiles_lazy_bash_completion gh gh completion -s bash

# --- Aliases -----------------------------------------------------------------

# Listing: Omarchy's ls is already eza's long view (plus lsa, lt, lta); these
# add the default profile's ll/la/l in the same style.
if command -v eza &>/dev/null; then
    alias ll='eza -lah --group-directories-first --icons=auto'
    alias la='eza -a --group-directories-first --icons=auto'
    alias l='eza -F --group-directories-first --icons=auto'
else
    alias ll='ls -alFh'
    alias la='ls -A'
    alias l='ls -CF'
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
command -v lazygit &>/dev/null && alias lg='lazygit'
command -v bat &>/dev/null && alias cat='bat'
alias py='python3'
if command -v fzf &>/dev/null; then
    alias fe='printenv | fzf'
    if command -v bat &>/dev/null; then
        alias fp="fzf --preview 'bat --style=numbers --color=always --line-range :500 {}'"
    else
        alias fp="fzf --preview 'cat {}'"
    fi
fi
if command -v nvim &>/dev/null; then
    alias v='nvim'
    alias vim='nvim'
fi
alias mkdir='mkdir -p'
alias grep='grep --color=auto'

# tmux (Omarchy's t attaches to or creates the "Work" session)
if command -v tmux &>/dev/null; then
    alias ta='tmux attach -t'
    alias tn='tmux new -s'
fi

# Git (Omarchy provides g, gcm, gcam, gcad, and the ga/gd worktree functions)
alias gs='git status'
alias gc='git commit'
alias gco='git checkout'
alias gb='git branch'
alias gp='git pull'
alias gl='git log --graph --pretty=format:"%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset" --abbrev-commit'

if command -v code-insiders &>/dev/null; then
    alias code-p='code-insiders --user-data-dir ~/.code-data/kariha70'
    alias code-w='code-insiders --user-data-dir ~/.code-data/michag'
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

if [[ -n ${BLE_VERSION-} ]]; then
    ble-attach
fi
