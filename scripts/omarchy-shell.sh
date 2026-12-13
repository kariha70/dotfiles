#!/bin/bash
# Compare the shipped Bash startup with the overlay in a disposable HOME.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
omarchy="${OMARCHY_PATH:-/usr/share/omarchy}"
[[ -r $omarchy/default/bash/rc ]] || { echo "Omarchy Bash defaults not found." >&2; exit 1; }
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -p "$scratch/.config/shell" "$scratch/.config/starship"
for file in "$root"/omarchy/.config/shell/*.sh; do
    [[ ${file##*/} == local.sh ]] || cp -L "$file" "$scratch/.config/shell/"
done
cp "$root/omarchy/.config/starship/dotfiles.toml" "$scratch/.config/starship/"
cd "$scratch"
# shellcheck disable=SC2016 # Expanded inside the test shell.
echo 'source "$OMARCHY_PATH/default/bash/rc"' >base
cp base overlay
# shellcheck disable=SC2016 # Expanded inside the test shell.
echo 'source "$HOME/.config/shell/personal.sh"' >>overlay
cat >check <<'CHECK'
source ./base
declare -A originals=() aliases=()
for name in "${!BASH_ALIASES[@]}"; do aliases[$name]=${BASH_ALIASES[$name]}; done
while read -r name; do
    [[ $name == _* ]] || originals[$name]=$(declare -f "$name")
done < <(compgen -A function)
source "$HOME/.config/shell/personal.sh"
result=0
for name in "${!aliases[@]}"; do
    if [[ ${BASH_ALIASES[$name]-} != "${aliases[$name]}" ]]; then
        echo "Omarchy alias changed: $name" >&2
        result=1
    fi
done
for name in "${!originals[@]}"; do
    current=$(declare -f "$name")
    if [[ $name == ssh ]]; then
        current=$(declare -f _dotfiles_omarchy_ssh)
        current=${current#_dotfiles_omarchy_}
    fi
    if [[ $current != "${originals[$name]}" || ( -v BASH_ALIASES[$name] && ! -v aliases[$name] ) ]]; then
        echo "Omarchy function changed: $name" >&2
        result=1
    fi
done
declare -F _dotfiles_ssh_run >/dev/null || result=1
exit "$result"
CHECK
clean=(env -i HOME="$scratch" USER="${USER:-test}" PATH="$PATH" TERM=xterm-256color OMARCHY_PATH="$omarchy")
case "${1:-check}" in
    check)
        if ! "${clean[@]}" bash --noprofile --norc -ic 'source ./check' </dev/null 2>stderr; then
            cat stderr >&2
            exit 1
        fi
        if grep -vE 'cannot set terminal process group|no job control|stty: .*standard input' stderr | grep .; then
            exit 1
        fi
        echo "Omarchy Bash aliases and functions preserved." ;;
    benchmark)
        "${clean[@]}" hyperfine --shell=none --warmup 3 --runs "${BENCH_RUNS:-15}" \
            'bash --noprofile --rcfile ./base -ic exit' 'bash --noprofile --rcfile ./overlay -ic exit' ;;
    *) echo "Usage: $0 [check|benchmark]" >&2; exit 2 ;;
esac
