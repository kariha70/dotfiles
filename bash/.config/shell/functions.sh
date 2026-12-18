# shellcheck shell=bash
# Shell functions shared by every profile, written for both bash and zsh.
#
# The default profile sources this from ~/.config/shell/common.sh; the Omarchy
# profile from ~/.config/shell/personal.sh, which reaches it through the
# symlink omarchy/.config/shell/functions.sh. Keep it free of anything that
# belongs to one profile: no PATH changes, no tool hooks, and no names that
# Omarchy defines (c, t, n, ff, ga, gd, ls, cd, ...).

# Source a tool's generated init or completion script, cached until the binary's
# timestamp changes in either direction (zero subprocesses on cache hit).
# Usage: _dotfiles_cached_completion <name> <command...>
_dotfiles_cached_completion() {
    local name="$1" bin shell="bash" cache tmp
    shift
    if [[ -n ${ZSH_VERSION-} ]]; then
        shell="zsh"
        # shellcheck disable=SC2154 # commands is zsh's built-in PATH hash table
        bin="${commands[$1]-}"
        [[ -n $bin ]] || return 0
    else
        bin="$(type -P -- "$1" 2>/dev/null)" || return 0
    fi
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/shell/$name.$shell"
    if [[ ! -s $cache || $bin -nt $cache || $bin -ot $cache ]]; then
        mkdir -p "${cache%/*}"
        # Write to a temporary file, stamp it with the binary's mtime, and
        # rename atomically so concurrent shells never source a partial file
        # and upgraded binaries with older build timestamps still invalidate.
        tmp="$cache.$$"
        if "$@" >"$tmp" 2>/dev/null && [[ -s $tmp ]]; then
            touch -r "$bin" "$tmp" 2>/dev/null || true
            mv -f "$tmp" "$cache"
            if [[ $shell == zsh ]]; then
                zcompile "$cache" 2>/dev/null || true
            fi
        else
            rm -f "$tmp"
            return 0
        fi
    fi
    # shellcheck source=/dev/null
    source "$cache"
}

# Register a bash completion for lazy on-demand loading via bash-completion 2.x
# (refreshing whenever the binary's timestamp changes), falling back to eager
# cached sourcing when bash-completion is not loaded.
# Usage: _dotfiles_lazy_bash_completion <name> <command...>
_dotfiles_lazy_bash_completion() {
    local name="$1" bin dest tmp
    shift
    bin="$(type -P -- "$1" 2>/dev/null)" || return 0
    if ! declare -F _completion_loader >/dev/null; then
        _dotfiles_cached_completion "$name" "$@"
        return
    fi
    if [[ -r /usr/share/bash-completion/completions/$name || -r /usr/share/bash-completion/completions/$name.bash ]]; then
        return 0
    fi
    dest="${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/$name"
    if [[ ! -s $dest || $bin -nt $dest || $bin -ot $dest ]]; then
        mkdir -p "${dest%/*}"
        tmp="$dest.$$"
        if "$@" >"$tmp" 2>/dev/null && [[ -s $tmp ]]; then
            touch -r "$bin" "$tmp" 2>/dev/null || true
            mv -f "$tmp" "$dest"
        else
            rm -f "$tmp"
        fi
    fi
}

# yazi: change to the directory yazi was in when it exits.
y() {
    local tmp cwd
    tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
    yazi "$@" --cwd-file="$tmp"
    if cwd="$(cat -- "$tmp")" && [[ -n $cwd && $cwd != "$PWD" ]]; then
        builtin cd -- "$cwd" || return
    fi
    rm -f -- "$tmp"
}

# Extract any common archive (shared by bash and zsh).
extract() {
    local file
    if (($# == 0)); then
        echo "Usage: extract <archive>..." >&2
        return 1
    fi
    for file in "$@"; do
        if [[ ! -f $file ]]; then
            echo "extract: '$file' is not a file" >&2
            return 1
        fi
        # tr rather than ${file,,}: macOS ships bash 3.2.
        case "$(printf '%s' "$file" | tr '[:upper:]' '[:lower:]')" in
            *.tar | *.tar.gz | *.tgz | *.tar.bz2 | *.tbz2 | *.tar.xz | *.txz | *.tar.zst | *.tzst) tar -xf "$file" ;;
            *.gz) gunzip -k "$file" ;;
            *.bz2) bunzip2 -k "$file" ;;
            *.xz) unxz -k "$file" ;;
            *.zst) unzstd "$file" ;;
            *.zip | *.jar) unzip "$file" ;;
            *.7z) 7z x "$file" ;;
            *.rar) unrar x "$file" ;;
            *)
                echo "extract: unsupported archive '$file'" >&2
                return 1
                ;;
        esac || return
    done
}

# Search the web from the terminal (shared by bash and zsh).
web_search() {
    local engine="$1" query url opener
    shift
    [[ -n ${ZSH_VERSION-} ]] && setopt local_options sh_word_split
    query="$(jq -rn --arg q "$*" '$q | @uri')"
    case "$engine" in
        google) url="https://www.google.com/search?q=$query" ;;
        ddg) url="https://duckduckgo.com/?q=$query" ;;
        github) url="https://github.com/search?q=$query" ;;
        *)
            echo "web_search: unknown engine '$engine'" >&2
            return 1
            ;;
    esac
    if [[ -n ${BROWSER-} ]]; then
        opener="$BROWSER"
    elif command -v xdg-open &>/dev/null; then
        opener="xdg-open"
    else
        opener="open"
    fi
    # shellcheck disable=SC2086 # BROWSER may carry arguments
    $opener "$url" >/dev/null 2>&1 &
    disown
}
alias google='web_search google'
alias ddg='web_search ddg'
