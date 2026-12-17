# shellcheck shell=bash
# Static Homebrew environment initialization and literal PATH helper shared by
# zsh (~/.zshrc, before Oh My Zsh and compinit) and bash (~/.config/shell/common.sh).
# Avoids spawning `brew shellenv` on every shell launch.

_dotfiles_prepend_path() {
    [[ -d $1 ]] || return 0
    local dir="$1" rest="${PATH:+$PATH:}" entry new_path="$1"
    while [[ -n $rest ]]; do
        entry="${rest%%:*}"
        rest="${rest#*:}"
        [[ -n $entry && $entry != "$dir" ]] || continue
        new_path="$new_path:$entry"
    done
    export PATH="$new_path"
}

if [[ -z ${HOMEBREW_PREFIX-} ]]; then
    _dotfiles_brew_bin="$(command -v brew 2>/dev/null || true)"
    case "$_dotfiles_brew_bin" in
        /opt/homebrew/bin/brew)
            export HOMEBREW_PREFIX="/opt/homebrew"
            export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
            export HOMEBREW_REPOSITORY="/opt/homebrew"
            ;;
        /usr/local/bin/brew)
            export HOMEBREW_PREFIX="/usr/local"
            export HOMEBREW_CELLAR="/usr/local/Cellar"
            export HOMEBREW_REPOSITORY="/usr/local/Homebrew"
            ;;
        *)
            # Honor Rosetta / Intel shells when both Homebrew prefixes exist.
            if [[ ${CPUTYPE:-${MACHTYPE:-}} == x86_64* && -x /usr/local/bin/brew ]]; then
                export HOMEBREW_PREFIX="/usr/local"
                export HOMEBREW_CELLAR="/usr/local/Cellar"
                export HOMEBREW_REPOSITORY="/usr/local/Homebrew"
            elif [[ -x /opt/homebrew/bin/brew ]]; then
                export HOMEBREW_PREFIX="/opt/homebrew"
                export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
                export HOMEBREW_REPOSITORY="/opt/homebrew"
            elif [[ -x /usr/local/bin/brew ]]; then
                export HOMEBREW_PREFIX="/usr/local"
                export HOMEBREW_CELLAR="/usr/local/Cellar"
                export HOMEBREW_REPOSITORY="/usr/local/Homebrew"
            fi
            ;;
    esac
    unset _dotfiles_brew_bin
fi

if [[ -n ${HOMEBREW_PREFIX-} ]]; then
    _dotfiles_prepend_path "$HOMEBREW_PREFIX/sbin"
    _dotfiles_prepend_path "$HOMEBREW_PREFIX/bin"

    # Assign FPATH without exporting so Oh My Zsh's later fpath additions do
    # not leak into child zsh processes (including `zsh -f`).
    if [[ -n ${ZSH_VERSION-} && -d "$HOMEBREW_PREFIX/share/zsh/site-functions" ]]; then
        FPATH="$HOMEBREW_PREFIX/share/zsh/site-functions${FPATH:+:$FPATH}"
    fi
    if [[ -d "$HOMEBREW_PREFIX/share/info" ]]; then
        case ":${INFOPATH:-}:" in
            *":$HOMEBREW_PREFIX/share/info:"*) ;;
            *) export INFOPATH="$HOMEBREW_PREFIX/share/info:${INFOPATH:-}" ;;
        esac
    fi
fi
