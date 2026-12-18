# shellcheck shell=bash
# mise runtime setup (shared by bash and zsh).
#
# Defaults to fast shims mode (0 ms startup, zero subprocesses): puts mise's
# shims directory on PATH so global defaults and per-project mise.toml versions
# resolve automatically, plus a lightweight `mise` wrapper that initializes
# shell integration on demand for `mise shell` / `mise sh` / `mise deactivate`.
#
# Set DOTFILES_MISE_MODE=activate to run full `mise activate` on startup
# (needed only if projects rely on mise.toml [env] hooks updating on every cd).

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
    if [ "${DOTFILES_MISE_MODE:-shims}" = "activate" ]; then
        # Generate activation per session: mise embeds session-specific PATH state
        # in its activation output, so it must not be cached across shells.
        if [ -n "${ZSH_VERSION:-}" ]; then
            eval "$("$MISE_BIN" activate zsh)"
        elif [ -n "${BASH_VERSION:-}" ]; then
            eval "$("$MISE_BIN" activate bash)"
        fi
    else
        _dotfiles_mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
        if [ -d "$_dotfiles_mise_shims" ]; then
            if declare -f _dotfiles_prepend_path >/dev/null 2>&1; then
                _dotfiles_prepend_path "$_dotfiles_mise_shims"
            else
                case ":$PATH:" in
                    *":$_dotfiles_mise_shims:"*) ;;
                    *) export PATH="$_dotfiles_mise_shims:$PATH" ;;
                esac
            fi
        fi
        unset _dotfiles_mise_shims

        # Keep the resolved binary path (works even if mise was found via the
        # Homebrew fallback and is not on PATH) and lazily activate mise on
        # demand when `mise shell` / `mise sh` is invoked.
        _DOTFILES_MISE_BIN="$MISE_BIN"
        mise() {
            local mise_bin="${_DOTFILES_MISE_BIN:-}" cmd="${1:-}" shell_name="" out=""
            if [ -z "$mise_bin" ] || [ ! -x "$mise_bin" ]; then
                echo "mise: executable not found" >&2
                return 127
            fi
            if [ "$#" -eq 0 ]; then
                command "$mise_bin"
                return
            fi
            shift
            case "$cmd" in
                deactivate|shell|sh)
                    case " $* " in
                        *" -h "*|*" --help "*) ;;
                        *)
                            if [ "$cmd" = "deactivate" ] && [ -z "${MISE_SHELL:-}" ]; then
                                return 0
                            fi
                            if [ -z "${MISE_SHELL:-}" ]; then
                                if [ -n "${ZSH_VERSION:-}" ]; then
                                    shell_name="zsh"
                                elif [ -n "${BASH_VERSION:-}" ]; then
                                    shell_name="bash"
                                fi
                                if [ -n "$shell_name" ]; then
                                    out="$(command "$mise_bin" activate "$shell_name")" || return $?
                                    [ -n "$out" ] && eval "$out"
                                fi
                            fi
                            out="$(command "$mise_bin" "$cmd" "$@")" || return $?
                            [ -n "$out" ] && eval "$out"
                            return $?
                            ;;
                    esac
                    ;;
            esac
            command "$mise_bin" "$cmd" "$@"
        }
    fi
fi
unset MISE_BIN
