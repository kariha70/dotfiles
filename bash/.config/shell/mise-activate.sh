# shellcheck shell=bash
# mise activation (shared by bash and zsh)
# Puts the global runtimes from install/mise.sh on PATH and switches to a
# project's own versions when entering a directory with a mise.toml.

# Same order as resolve_mise_bin in install/lib/helpers.sh.
MISE_BIN=""
if [ -x "$HOME/.local/bin/mise" ]; then
    MISE_BIN="$HOME/.local/bin/mise"
elif command -v mise >/dev/null 2>&1; then
    MISE_BIN="$(command -v mise)"
else
    for candidate in /opt/homebrew/bin/mise /usr/local/bin/mise; do
        if [ -x "$candidate" ]; then
            MISE_BIN="$candidate"
            break
        fi
    done
    unset candidate
fi

if [ -n "$MISE_BIN" ]; then
    if [ -n "${ZSH_VERSION:-}" ]; then
        if declare -f _dotfiles_cached_completion >/dev/null 2>&1; then
            _dotfiles_cached_completion mise-activate "$MISE_BIN" activate zsh
        else
            eval "$("$MISE_BIN" activate zsh)"
        fi
    elif [ -n "${BASH_VERSION:-}" ]; then
        if declare -F _dotfiles_cached_completion >/dev/null 2>&1; then
            _dotfiles_cached_completion mise-activate "$MISE_BIN" activate bash
        else
            eval "$("$MISE_BIN" activate bash)"
        fi
    fi
fi
unset MISE_BIN
