# shellcheck shell=bash
# Loaded by personal.sh. Check the script header first (in-process, <1 ms)
# and fall back to pacman only when the script does not declare a version
# (some VCS builds only expose a package revision).
_dotfiles_ble_supported() {
    local file="$1" info version="" line lines=0
    while IFS= read -r line; do
        if [[ $line =~ ^[[:space:]]*(_ble_init_version|BLE_VERSION)=([0-9]+)\.([0-9]+) ]]; then
            (( BASH_REMATCH[2] > 0 || BASH_REMATCH[3] >= 4 ))
            return
        fi
        lines=$((lines + 1))
        (( lines < 200 )) || break
    done <"$file"
    if info=$(LC_ALL=C pacman -Qo -- "$file" 2>/dev/null); then
        version=${info##* }
        version=${version#*:}
    fi
    if [[ $version =~ ^v?([0-9]+)\.([0-9]+) ]]; then
        (( BASH_REMATCH[1] > 0 || BASH_REMATCH[2] >= 4 ))
        return
    fi
    return 1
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
if [[ -n ${BLE_VERSION-} ]] && declare -F starship_precmd >/dev/null; then
    _dotfiles_starship_bin="$(type -P -- starship 2>/dev/null || true)"
    _dotfiles_starship_cache="${XDG_CACHE_HOME:-$HOME/.cache}/shell/starship-blesh.bash"
    if [[ -n $_dotfiles_starship_bin ]]; then
        if [[ ! -s $_dotfiles_starship_cache || $_dotfiles_starship_bin -nt $_dotfiles_starship_cache || $_dotfiles_starship_bin -ot $_dotfiles_starship_cache ]]; then
            mkdir -p "${_dotfiles_starship_cache%/*}"
            _dotfiles_tmp="$_dotfiles_starship_cache.$$"
            if starship init bash --print-full-init >"$_dotfiles_tmp" 2>/dev/null && [[ -s $_dotfiles_tmp ]]; then
                touch -r "$_dotfiles_starship_bin" "$_dotfiles_tmp" 2>/dev/null || true
                mv -f "$_dotfiles_tmp" "$_dotfiles_starship_cache"
            else
                rm -f "$_dotfiles_tmp"
            fi
            unset _dotfiles_tmp
        fi
        if [[ -s $_dotfiles_starship_cache && ! $_dotfiles_starship_bin -nt $_dotfiles_starship_cache && ! $_dotfiles_starship_bin -ot $_dotfiles_starship_cache ]]; then
            _dotfiles_pc=()
            for _dotfiles_cmd in ${STARSHIP_PROMPT_COMMAND:+"$STARSHIP_PROMPT_COMMAND"} "${PROMPT_COMMAND[@]}"; do
                [[ $_dotfiles_cmd == starship_precmd ]] || _dotfiles_pc+=("$_dotfiles_cmd")
            done
            PROMPT_COMMAND=("${_dotfiles_pc[@]}")
            # shellcheck disable=SC2016 # literal starship PS0 prefix
            PS0="${PS0#'${STARSHIP_START_TIME:'*',0)):0}'}"
            unset STARSHIP_PROMPT_COMMAND _dotfiles_pc _dotfiles_cmd
            # shellcheck source=/dev/null
            source "$_dotfiles_starship_cache"
        fi
    fi
    unset _dotfiles_starship_bin _dotfiles_starship_cache
fi
