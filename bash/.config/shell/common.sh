# shellcheck shell=bash
# Interactive setup shared by bash and zsh in the default profile.
#
# Sourced at the end of ~/.bashrc and ~/.zshrc, after each shell's own setup
# (prompt, Oh My Zsh), so both shells get the same PATH, tool hooks,
# completions, aliases, and functions from one place. Only what differs
# between the shells stays in the rc files. The Omarchy profile has its own
# layer (omarchy/.config/shell/personal.sh) and shares functions.sh with this
# one.

if [[ -n ${ZSH_VERSION-} ]]; then
    _dotfiles_shell="zsh"
else
    _dotfiles_shell="bash"
fi
_dotfiles_shell_dir="$HOME/.config/shell"

# --- PATH --------------------------------------------------------------------

# Load _dotfiles_prepend_path and static Homebrew setup when not already loaded
# by ~/.zshrc (e.g., interactive bash, or zsh sourcing common.sh directly).
if ! declare -f _dotfiles_prepend_path >/dev/null 2>&1; then
    if [[ -f $_dotfiles_shell_dir/homebrew.sh ]]; then
        # shellcheck source=bash/.config/shell/homebrew.sh
        . "$_dotfiles_shell_dir/homebrew.sh"
    else
        _dotfiles_prepend_path() {
            [[ -d $1 ]] || return 0
            case ":$PATH:" in
                *":$1:"*) ;;
                *) export PATH="$1:$PATH" ;;
            esac
        }
    fi
fi
if [[ -n ${HOMEBREW_PREFIX-} ]]; then
    # Homebrew's rustup formula is keg-only, so its rustc/cargo/rustup proxies
    # live under $HOMEBREW_PREFIX/opt/rustup/bin rather than ~/.cargo/bin.
    _dotfiles_prepend_path "$HOMEBREW_PREFIX/opt/rustup/bin"
fi

_dotfiles_prepend_path "$HOME/.local/bin"

if [[ -f $HOME/.cargo/env ]]; then
    # shellcheck source=/dev/null
    . "$HOME/.cargo/env"
else
    _dotfiles_prepend_path "$HOME/.cargo/bin"
fi

if [[ -d $HOME/.bun/bin ]]; then
    export BUN_INSTALL="$HOME/.bun"
    _dotfiles_prepend_path "$BUN_INSTALL/bin"
fi

# --- fzf ---------------------------------------------------------------------

# bat and fd are installed under their upstream names (install/release-tools.sh);
# Ubuntu's own packages call them batcat and fdfind, so fall back to those.
_dotfiles_fd=""
if command -v fd &>/dev/null; then
    _dotfiles_fd="fd"
elif command -v fdfind &>/dev/null; then
    _dotfiles_fd="fdfind"
fi
if [[ -n $_dotfiles_fd ]]; then
    export FZF_DEFAULT_COMMAND="$_dotfiles_fd --type f --hidden --follow --exclude .git"
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi

_dotfiles_bat=""
if command -v bat &>/dev/null; then
    _dotfiles_bat="bat"
elif command -v batcat &>/dev/null; then
    _dotfiles_bat="batcat"
fi
if [[ -n $_dotfiles_bat ]]; then
    export FZF_CTRL_T_OPTS="--preview '$_dotfiles_bat -n --color=always {}' --bind 'ctrl-/:change-preview-window(down|hidden|)'"
    # bat as the man pager.
    export MANPAGER="sh -c 'col -bx | $_dotfiles_bat -l man -p'"
fi
unset _dotfiles_fd _dotfiles_bat

# --- Functions ---------------------------------------------------------------

if [[ -f $_dotfiles_shell_dir/functions.sh ]]; then
    # shellcheck source=bash/.config/shell/functions.sh
    . "$_dotfiles_shell_dir/functions.sh"
fi

if [[ -f $_dotfiles_shell_dir/ssh-theme.sh ]]; then
    # shellcheck source=bash/.config/shell/ssh-theme.sh
    . "$_dotfiles_shell_dir/ssh-theme.sh"
fi

if [[ -z ${RIPGREP_CONFIG_PATH-} && -f ${XDG_CONFIG_HOME:-$HOME/.config}/ripgreprc ]]; then
    export RIPGREP_CONFIG_PATH="${XDG_CONFIG_HOME:-$HOME/.config}/ripgreprc"
fi

# --- Tool hooks and completions ----------------------------------------------

if command -v fzf &>/dev/null; then
    _dotfiles_fzf_loaded=0
    if declare -f _dotfiles_cached_completion >/dev/null 2>&1; then
        _dotfiles_cached_completion fzf-init fzf "--$_dotfiles_shell"
        [[ -s "${XDG_CACHE_HOME:-$HOME/.cache}/shell/fzf-init.$_dotfiles_shell" ]] && _dotfiles_fzf_loaded=1
    elif _dotfiles_fzf_out="$(fzf "--$_dotfiles_shell" 2>/dev/null)" && [[ -n $_dotfiles_fzf_out ]]; then
        eval "$_dotfiles_fzf_out" || true
        _dotfiles_fzf_loaded=1
    fi
    unset _dotfiles_fzf_out
    # Fall back to packaged scripts when an older distro fzf (< 0.48) lacks --zsh/--bash.
    if [[ $_dotfiles_fzf_loaded -eq 0 ]]; then
        for _dotfiles_fzf_dir in \
            "${HOMEBREW_PREFIX:+${HOMEBREW_PREFIX}/opt/fzf/shell}" \
            /usr/share/doc/fzf/examples \
            /usr/share/fzf \
            "$HOME/.fzf/shell"; do
            [[ -n $_dotfiles_fzf_dir && -d $_dotfiles_fzf_dir ]] || continue
            # shellcheck source=/dev/null
            [[ -r "$_dotfiles_fzf_dir/completion.$_dotfiles_shell" ]] && . "$_dotfiles_fzf_dir/completion.$_dotfiles_shell"
            # shellcheck source=/dev/null
            [[ -r "$_dotfiles_fzf_dir/key-bindings.$_dotfiles_shell" ]] && . "$_dotfiles_fzf_dir/key-bindings.$_dotfiles_shell"
            break
        done
        unset _dotfiles_fzf_dir
    fi
    unset _dotfiles_fzf_loaded
fi

if command -v direnv &>/dev/null; then
    if declare -f _dotfiles_cached_completion >/dev/null 2>&1; then
        _dotfiles_cached_completion direnv-hook direnv hook "$_dotfiles_shell"
    else
        eval "$(direnv hook "$_dotfiles_shell")" || true
    fi
fi

if command -v zoxide &>/dev/null; then
    if declare -f _dotfiles_cached_completion >/dev/null 2>&1; then
        _dotfiles_cached_completion zoxide-init zoxide init "$_dotfiles_shell"
    else
        eval "$(zoxide init "$_dotfiles_shell")" || true
    fi
fi

if [[ $_dotfiles_shell == bash ]] && declare -F _dotfiles_lazy_bash_completion >/dev/null; then
    command -v kubectl &>/dev/null && _dotfiles_lazy_bash_completion kubectl kubectl completion bash
    command -v helm &>/dev/null && _dotfiles_lazy_bash_completion helm helm completion bash
    command -v gh &>/dev/null && _dotfiles_lazy_bash_completion gh gh completion -s bash
elif declare -f _dotfiles_cached_completion >/dev/null 2>&1; then
    # Skip generating cached zsh completions when compinit already registered
    # them (e.g., from Homebrew's site-functions on fpath).
    # shellcheck disable=SC2154 # _comps is populated by zsh compinit
    if command -v kubectl &>/dev/null && { [[ $_dotfiles_shell != zsh ]] || [[ -z ${_comps[kubectl]-} ]]; }; then
        _dotfiles_cached_completion kubectl kubectl completion "$_dotfiles_shell"
    fi
    # shellcheck disable=SC2154
    if command -v helm &>/dev/null && { [[ $_dotfiles_shell != zsh ]] || [[ -z ${_comps[helm]-} ]]; }; then
        _dotfiles_cached_completion helm helm completion "$_dotfiles_shell"
    fi
    # shellcheck disable=SC2154
    if command -v gh &>/dev/null && { [[ $_dotfiles_shell != zsh ]] || [[ -z ${_comps[gh]-} ]]; }; then
        _dotfiles_cached_completion gh gh completion -s "$_dotfiles_shell"
    fi
fi

# mise: Node.js and Go runtimes (global defaults + per-project mise.toml)
MISE_ACTIVATE="${MISE_ACTIVATE:-$_dotfiles_shell_dir/mise-activate.sh}"
if [[ -f $MISE_ACTIVATE ]]; then
    # shellcheck source=bash/.config/shell/mise-activate.sh
    . "$MISE_ACTIVATE"
fi

# --- Aliases -----------------------------------------------------------------

# After Oh My Zsh, so these win over its git plugin's aliases.
if [[ -f $_dotfiles_shell_dir/aliases-common.sh ]]; then
    # shellcheck source=bash/.config/shell/aliases-common.sh
    . "$_dotfiles_shell_dir/aliases-common.sh"
fi
if [[ -f $HOME/.bash_aliases ]]; then
    # shellcheck source=bash/.bash_aliases
    . "$HOME/.bash_aliases"
fi

if command -v kubectl &>/dev/null; then
    alias k='kubectl'
    # zsh completes aliases by itself.
    if [[ $_dotfiles_shell == bash ]]; then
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
fi

# --- History -----------------------------------------------------------------

# atuin replaces Ctrl-R (and Up) with its synced history search.
if [[ -f $HOME/.atuin/bin/env ]]; then
    # shellcheck source=/dev/null
    . "$HOME/.atuin/bin/env"
fi
if command -v atuin &>/dev/null; then
    # Pre-generate an RFC 9562 UUIDv7 session ID in-process (Zsh / Bash 5+) to
    # skip forking `atuin uuid` (~7 ms) on every shell launch.
    if [[ -z ${ATUIN_SESSION-} || ${ATUIN_SHLVL-} != "$SHLVL" ]]; then
        _dotfiles_ms=""
        if [[ -n ${ZSH_VERSION-} ]]; then
            zmodload -F zsh/datetime p:EPOCHREALTIME 2>/dev/null || true
        fi
        if [[ -n ${EPOCHREALTIME-} ]]; then
            _dotfiles_ms="${EPOCHREALTIME/./}"
            _dotfiles_ms="${_dotfiles_ms:0:13}"
        fi
        if [[ $_dotfiles_ms =~ ^[0-9]{13}$ ]]; then
            printf -v ATUIN_SESSION '%08x%04x7%03x%04x%04x%04x%04x' \
                "$(( _dotfiles_ms >> 16 ))" \
                "$(( _dotfiles_ms & 0xffff ))" \
                "$(( RANDOM & 0x0fff ))" \
                "$(( (RANDOM & 0x3fff) | 0x8000 ))" \
                "$(( ((RANDOM & 0xff) << 8) | (RANDOM & 0xff) ))" \
                "$(( ((RANDOM & 0xff) << 8) | (RANDOM & 0xff) ))" \
                "$(( ((RANDOM & 0xff) << 8) | (RANDOM & 0xff) ))"
            export ATUIN_SESSION
            export ATUIN_SHLVL="$SHLVL"
        fi
        unset _dotfiles_ms
    fi
    if [[ -n ${ATUIN_NOBIND+x} ]] || ! declare -f _dotfiles_cached_completion >/dev/null 2>&1; then
        eval "$(atuin init "$_dotfiles_shell")" || true
    else
        _dotfiles_cached_completion atuin-init atuin init "$_dotfiles_shell"
    fi
fi

# Machine-specific untracked overrides (tokens, work aliases, env vars).
if [[ -f $_dotfiles_shell_dir/local.sh ]]; then
    # shellcheck source=/dev/null
    . "$_dotfiles_shell_dir/local.sh"
fi

unset -f _dotfiles_prepend_path
unset _dotfiles_shell _dotfiles_shell_dir
