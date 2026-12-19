#!/bin/bash
# Read-only checks for the installed Omarchy profile.
set -eo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$root/install/lib/helpers.sh"
source "$root/install/lib/omarchy.sh"

if ! is_omarchy; then
    echo "Default profile detected. Omarchy diagnostics require the Omarchy profile."
    exit 1
fi
echo "Omarchy profile detected."
require_omarchy_config_home
omarchy_options
failed=0
problem() {
    echo "  ! $*" >&2
    failed=1
}
commands=(bash git python3 stow delta pacman omarchy starship mise jq)
if omarchy_group development; then
    commands+=(omarchy-install-dev-env direnv "${OMARCHY_RUNTIMES[@]}")
    if ! is_true "${SKIP_RUST:-0}"; then commands+=(rustup rustc cargo); fi
    if ! is_true "${SKIP_GH:-0}"; then commands+=(gh omarchy-pkg-add-curated); fi
fi
if omarchy_group ai; then
    commands+=(omarchy-install-ai-cli herdr pi)
    for agent in "${OMARCHY_AGENTS[@]}"; do
        omarchy install ai cli --check "$agent" >/dev/null 2>&1 || problem "Missing AI CLI: $agent"
    done
fi
if omarchy_group kubernetes; then commands+=(kubectl helm); fi
if omarchy_group terminal; then commands+=(atuin hyperfine); fi
if omarchy_group azure && ! is_true "${SKIP_AZURE_CLI:-0}"; then commands+=(az); fi
for cmd in "${commands[@]}"; do
    command -v "$cmd" >/dev/null || problem "Missing command: $cmd"
done
for dir in .config/{git,shell,starship,atuin,opencode} .agents .claude .codex .copilot .gemini; do
    [[ -d $HOME/$dir && ! -L $HOME/$dir ]] || problem "Expected real directory ~/$dir"
done
for src in "$root"/omarchy/.config/{git/*,shell/*.sh,starship/*.toml,atuin/*.toml,ripgreprc,opencode/AGENTS.md} \
    "$root"/omarchy/{.agents/instructions.md,.claude/CLAUDE.md,.codex/AGENTS.md,.copilot/copilot-instructions.md,.gemini/AGENTS.md}; do
    [[ ${src##*/} != local.sh ]] || continue
    dest="$HOME/${src#"$root/omarchy/"}"
    [[ -L $dest && $dest -ef $src ]] || problem "Missing or incorrect link: $dest"
done
for path in "$HOME/.bashrc" "$HOME/.config/git/config"; do
    [[ -f $path && ! -L $path ]] || problem "Expected regular file: $path"
done
python3 -B "$root/install/lib/hooks.py" check || problem "Check Bash and Git includes."
git config --global --includes --list >/dev/null || problem "Invalid global Git configuration."
if ! git config --global --includes --show-origin --get-all core.pager | grep -F 'dotfiles.gitconfig' >/dev/null; then
    problem "Git is not loading the shared configuration."
fi
[[ -r ${OMARCHY_PATH:-/usr/share/omarchy}/install/omarchy-base.packages ]] || problem "Missing Omarchy base manifest."
bash "$root/scripts/check-tool-parity.sh" || problem "Check package declarations."
bash "$root/scripts/omarchy-shell.sh" check || problem "Check for shell conflicts."
if (( failed )); then exit 1; fi
echo "Omarchy checks passed."
