# shellcheck shell=bash
# Highlight interactive SSH sessions with a temporary terminal tint via
# xterm OSC 10/11/12 (foreground, background, cursor) and reset via
# OSC 110/111/112 when ssh exits.
#
# Shared by default bash/zsh (common.sh) and Omarchy bash (personal.sh).
# See docs/research/ssh-session-terminal-theme.md for design details.
#
# Configuration:
#   SSH_THEME_ENABLED=0              Disable the wrapper
#   SSH_THEME_FOREGROUND='#f8e7e7'   #RRGGBB foreground color
#   SSH_THEME_BACKGROUND='#2b161b'   #RRGGBB background color
#   SSH_THEME_CURSOR='#ff6b6b'       #RRGGBB cursor color

_dotfiles_ssh_valid_hex() {
    local re='^#[0-9A-Fa-f]{6}$'
    [[ $1 =~ $re ]]
}

_dotfiles_ssh_reset_colors() {
    # \033\134 is ESC \ (ST) without triggering shellcheck SC1003.
    printf '\033]110\033\134\033]111\033\134\033]112\033\134'
}

_dotfiles_ssh_get_trap() {
    if [[ -n ${ZSH_VERSION-} ]]; then
        trap | awk -v sig="$1" '$NF == sig { print; exit }'
    else
        trap -p "$1"
    fi
}

_dotfiles_ssh_run() {
    if [[ -n ${BASH_VERSION-} ]] && declare -F _dotfiles_omarchy_ssh >/dev/null; then
        _dotfiles_omarchy_ssh "$@"
    else
        command ssh "$@"
    fi
}

ssh() {
    local fg bg cur rc arg old_int old_term interrupted=0

    # Skip when explicitly disabled, not attached to a TTY, or inside tmux
    # (tmux/.tmux.conf keeps allow-passthrough off).
    if [[ ${SSH_THEME_ENABLED:-1} == 0 || ! -t 0 || ! -t 1 || -n ${TMUX-} ]]; then
        _dotfiles_ssh_run "$@"
        return
    fi

    # Skip quick non-session flags (version, effective config, mux control).
    for arg in "$@"; do
        case "$arg" in
            --) break ;;
            -V | -G | -O | -O*)
                _dotfiles_ssh_run "$@"
                return
                ;;
        esac
    done

    fg="${SSH_THEME_FOREGROUND:-#f8e7e7}"
    bg="${SSH_THEME_BACKGROUND:-#2b161b}"
    cur="${SSH_THEME_CURSOR:-#ff6b6b}"
    _dotfiles_ssh_valid_hex "$fg" || fg='#f8e7e7'
    _dotfiles_ssh_valid_hex "$bg" || bg='#2b161b'
    _dotfiles_ssh_valid_hex "$cur" || cur='#ff6b6b'

    # Catch INT/TERM so Ctrl-C while connecting does not abort the function
    # before colors are reset; restore any pre-existing traps afterward.
    old_int="$(_dotfiles_ssh_get_trap INT 2>/dev/null || true)"
    old_term="$(_dotfiles_ssh_get_trap TERM 2>/dev/null || true)"
    # shellcheck disable=SC2034 # updated by the trap handler below
    trap 'interrupted=1' INT TERM

    printf '\033]10;%s\033\134\033]11;%s\033\134\033]12;%s\033\134' "$fg" "$bg" "$cur"
    _dotfiles_ssh_run "$@"
    rc=$?

    _dotfiles_ssh_reset_colors
    if [[ -n $old_int ]]; then
        eval "$old_int"
    else
        trap - INT
    fi
    if [[ -n $old_term ]]; then
        eval "$old_term"
    else
        trap - TERM
    fi
    if (( interrupted )) && (( rc == 0 )); then
        rc=130
    fi
    return "$rc"
}
