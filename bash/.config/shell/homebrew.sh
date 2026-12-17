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
    if [[ -x /opt/homebrew/bin/brew ]]; then
        export HOMEBREW_PREFIX="/opt/homebrew"
        export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
        export HOMEBREW_REPOSITORY="/opt/homebrew"
    elif [[ -x /usr/local/bin/brew ]]; then
        export HOMEBREW_PREFIX="/usr/local"
        export HOMEBREW_CELLAR="/usr/local/Cellar"
        export HOMEBREW_REPOSITORY="/usr/local/Homebrew"
    fi
fi

if [[ -n ${HOMEBREW_PREFIX-} ]]; then
    _dotfiles_prepend_path "$HOMEBREW_PREFIX/sbin"
    _dotfiles_prepend_path "$HOMEBREW_PREFIX/bin"

    if [[ -n ${ZSH_VERSION-} && -d "$HOMEBREW_PREFIX/share/zsh/site-functions" ]]; then
        export FPATH="$HOMEBREW_PREFIX/share/zsh/site-functions${FPATH:+:$FPATH}"
    fi
    if [[ -d "$HOMEBREW_PREFIX/share/info" ]]; then
        case ":${INFOPATH:-}:" in
            *":$HOMEBREW_PREFIX/share/info:"*) ;;
            *) export INFOPATH="$HOMEBREW_PREFIX/share/info:${INFOPATH:-}" ;;
        esac
    fi
fi
