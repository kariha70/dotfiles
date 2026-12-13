# shellcheck shell=bash
# Loaded by personal.sh. Use the package version if available. Some VCS
# builds only expose a revision number, so check the script as a fallback.
_dotfiles_ble_supported() {
    local file="$1" info version="" line
    if info=$(LC_ALL=C pacman -Qo -- "$file" 2>/dev/null); then
        version=${info##* }
        version=${version#*:}
    fi
    if [[ $version =~ ^v?([0-9]+)\.([0-9]+) ]]; then
        (( BASH_REMATCH[1] > 0 || BASH_REMATCH[2] >= 4 ))
        return
    else
        while IFS= read -r line; do
            if [[ $line =~ ^[[:space:]]*(_ble_init_version|BLE_VERSION)=([0-9]+)\.([0-9]+) ]]; then
                (( BASH_REMATCH[2] > 0 || BASH_REMATCH[3] >= 4 ))
                return
            fi
        done <"$file"
        return 1
    fi
}

[[ -r /usr/share/blesh/ble.sh ]] || return 0
if ! _dotfiles_ble_supported /usr/share/blesh/ble.sh; then
    echo "Skipping ble.sh (requires 0.4+)." >&2
    return 0
fi
# shellcheck source=/dev/null
source /usr/share/blesh/ble.sh --attach=none || return 0
declare -F ble-attach >/dev/null || return 0
# shellcheck disable=SC2034 # consumed by personal.sh
_dotfiles_ble_attach=1

# Omarchy ran `starship init` before ble.sh was loaded, so starship hooked
# PROMPT_COMMAND and PS0. Drop those hooks and init again so starship uses
# ble.sh's own hooks (accurate exit codes and command timing).
if [[ -n ${BLE_VERSION-} ]] && declare -F starship_precmd >/dev/null &&
    _dotfiles_init=$(starship init bash --print-full-init) && [[ -n $_dotfiles_init ]]; then
    _dotfiles_pc=()
    for _dotfiles_cmd in ${STARSHIP_PROMPT_COMMAND:+"$STARSHIP_PROMPT_COMMAND"} "${PROMPT_COMMAND[@]}"; do
        [[ $_dotfiles_cmd == starship_precmd ]] || _dotfiles_pc+=("$_dotfiles_cmd")
    done
    PROMPT_COMMAND=("${_dotfiles_pc[@]}")
    # shellcheck disable=SC2016 # literal starship PS0 prefix
    PS0="${PS0#'${STARSHIP_START_TIME:'*',0)):0}'}"
    unset STARSHIP_PROMPT_COMMAND _dotfiles_pc _dotfiles_cmd
    eval "$_dotfiles_init"
fi
unset _dotfiles_init
