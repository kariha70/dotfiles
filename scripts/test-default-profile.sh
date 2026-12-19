#!/bin/bash

# Check the default profile's configuration in a throwaway HOME: existing
# files are backed up, the stow packages are linked, the Omarchy overlay is not,
# a second run changes nothing, and interactive bash and zsh load the shared
# shell layer (~/.config/shell/common.sh) cleanly.

set -e
set -o pipefail

# Keep the caller's XDG paths, skip flags and interactive settings out of fixtures.
if [[ ${DOTFILES_TEST_CLEAN-} != 1 ]]; then
    exec env -i DOTFILES_TEST_CLEAN=1 PATH="$PATH" TERM="${TERM:-dumb}" TMPDIR="${TMPDIR:-/tmp}" \
        HOME="$HOME" USER="${USER:-test}" bash "$0"
fi

SOURCE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-default-profile.XXXXXX")"
TEST_HOME="$TEST_ROOT/home"

cleanup() {
    rm -rf -- "$TEST_ROOT"
}
trap cleanup EXIT

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

if ! command -v stow >/dev/null 2>&1; then
    fail "GNU Stow is required to run this test (install with 'omarchy pkg add stow' or your package manager)."
fi

# A distribution's own ~/.bashrc, which the stowed one replaces.
mkdir -p "$TEST_HOME/.local/bin"
echo "# distro bashrc" >"$TEST_HOME/.bashrc"
mkdir -p "$TEST_HOME/.copilot"
echo "# Personal instructions" >"$TEST_HOME/.copilot/copilot-instructions.md"

run_bootstrap() {
    HOME="$TEST_HOME" \
    XDG_CONFIG_HOME="$TEST_HOME/.config" \
    XDG_CACHE_HOME="$TEST_HOME/.cache" \
    DOTFILES_PROFILE=default \
    ONLY_STOW=1 \
    SKIP_GIT_SIGNING=1 \
    SKIP_GIT_CREDENTIALS=1 \
    SKIP_SHELL=1 \
    bash "$SOURCE_ROOT/bootstrap.sh" >"$TEST_ROOT/bootstrap.log" 2>&1 \
        || { cat "$TEST_ROOT/bootstrap.log"; fail "bootstrap exited with an error"; }
}

snapshot() {
    python3 -B "$SOURCE_ROOT/scripts/snapshot-home.py" "$TEST_HOME"
}

run_bootstrap
grep -q "(default profile)" "$TEST_ROOT/bootstrap.log" || fail "bootstrap did not select the default profile"
grep -q "Omarchy" "$TEST_ROOT/bootstrap.log" && fail "an Omarchy step ran"

# The existing ~/.bashrc is backed up once, then replaced by the stowed link.
backups=("$TEST_HOME"/.bashrc.backup.*)
if [ "${#backups[@]}" != 1 ] || [ "$(cat "${backups[0]}")" != "# distro bashrc" ]; then
    fail "existing ~/.bashrc was not backed up"
fi

# Every stow package is linked; the shared shell layer resolves into bash/.
for spec in \
    ".bashrc|bash/.bashrc" ".bash_aliases|bash/.bash_aliases" \
    ".config/shell/common.sh|bash/.config/shell/common.sh" \
    ".config/shell/functions.sh|bash/.config/shell/functions.sh" \
    ".config/shell/aliases-common.sh|bash/.config/shell/aliases-common.sh" \
    ".config/shell/ssh-theme.sh|bash/.config/shell/ssh-theme.sh" \
    ".config/shell/homebrew.sh|bash/.config/shell/homebrew.sh" \
    ".config/shell/mise-activate.sh|bash/.config/shell/mise-activate.sh" \
    ".config/atuin/config.toml|bash/.config/atuin/config.toml" \
    ".config/ripgreprc|bash/.config/ripgreprc" \
    ".zshrc|zsh/.zshrc" ".zlogin|zsh/.zlogin" \
    ".gitconfig|git/.gitconfig" ".gitignore_global|git/.gitignore_global" \
    ".config/git/dotfiles.gitconfig|git/.config/git/dotfiles.gitconfig" \
    ".vimrc|vim/.vimrc" ".tmux.conf|tmux/.tmux.conf" ".config/nvim|nvim/.config/nvim"; do
    [ "$TEST_HOME/${spec%%|*}" -ef "$SOURCE_ROOT/${spec#*|}" ] || fail "HOME/${spec%%|*} does not link to ${spec#*|}"
done

# All agents share one file. Their settings and skills must stay outside the checkout.
for file in .agents/instructions.md .claude/CLAUDE.md .codex/AGENTS.md \
    .copilot/copilot-instructions.md .gemini/AGENTS.md .config/opencode/AGENTS.md; do
    [ ! -L "$TEST_HOME/${file%/*}" ] || fail "HOME/${file%/*} was folded into the repository"
    [ "$TEST_HOME/$file" -ef "$SOURCE_ROOT/ai/.agents/instructions.md" ] || fail "wrong instructions for $file"
done
for skill in unslop technical-writing; do
    grep -Fq ".agents/skills/$skill/SKILL.md" "$TEST_HOME/.agents/instructions.md" || fail "missing $skill reference"
done
grep -Fxq '# Personal instructions' "$TEST_HOME"/.copilot/copilot-instructions.md.backup.* || fail "missing Copilot backup"

# The Omarchy overlay stays out.
for file in .config/shell/personal.sh .config/git/config .config/git/ignore .config/starship; do
    if [ -e "$TEST_HOME/$file" ] || [ -L "$TEST_HOME/$file" ]; then
        fail "HOME/$file belongs to the omarchy profile"
    fi
done
grep -q "dotfiles personal layer" "$TEST_HOME/.bashrc" && fail "the Omarchy hook was added to ~/.bashrc"

# The Omarchy overlay shares these with this profile instead of copying them.
for shared in \
    bash/.config/shell/functions.sh \
    bash/.config/shell/aliases-common.sh \
    bash/.config/shell/ssh-theme.sh \
    bash/.config/atuin/config.toml \
    bash/.config/ripgreprc \
    git/.config/git/dotfiles.gitconfig; do
    [ "$SOURCE_ROOT/omarchy/${shared#*/}" -ef "$SOURCE_ROOT/$shared" ] \
        || fail "omarchy/${shared#*/} is not a link to the shared $shared"
done
[ ! -L "$TEST_HOME/.config/git" ] || fail "HOME/.config/git was folded into the repository"
[ ! -L "$TEST_HOME/.config/atuin" ] || fail "HOME/.config/atuin was folded into the repository"
[ ! -L "$TEST_HOME/.config/shell" ] || fail "HOME/.config/shell was folded into the repository"
echo 'export DOTFILES_LOCAL_TEST=default-ok' >"$TEST_HOME/.config/shell/local.sh"
[ ! -e "$SOURCE_ROOT/bash/.config/shell/local.sh" ] || fail "writing HOME/.config/shell/local.sh leaked into the repository"
rm -f "$TEST_HOME/.config/shell/local.sh"

git_get() {
    HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" GIT_CONFIG_NOSYSTEM=1 git config --global --includes --get "$1"
}
# ~/.gitconfig gets identity and delta from the shared settings, adds its own,
# and refuses to guess an identity if the shared file is ever missing.
[ -n "$(git_get user.email)" ] || fail "identity not included from dotfiles.gitconfig"
[ "$(git_get core.editor)" = vim ] || fail "default-profile settings missing from ~/.gitconfig"
[ "$(git_get user.useConfigOnly)" = true ] || fail "user.useConfigOnly not set"
[ "$(git_get init.defaultBranch)" = main ] || fail "init.defaultBranch not configured"
[ "$(git_get core.pager)" = delta ] || fail "delta pager not configured"

# Second run: nothing changes, no further backups.
before="$(snapshot)"
run_bootstrap
after="$(snapshot)"
[ "$before" = "$after" ] || { diff <(echo "$before") <(echo "$after") || true; fail "second run changed HOME"; }

# Interactive shells run with the tools the machine has, but from the
# throwaway HOME and in a clean environment, so hooks that keep state or look
# up the directory tree (atuin, zoxide, mise) do not see the real one.
run_shell() {
    (cd "$TEST_HOME" && env -i HOME="$TEST_HOME" PATH="$PATH" TERM="${TERM:-dumb}" \
        "$@" 2>"$TEST_ROOT/stderr" </dev/null)
}
check_stderr() {
    if grep -v -e 'cannot set terminal process group' -e 'no job control' -e 'stty: .*standard input' \
        -e "can't change option: zle" "$TEST_ROOT/stderr" | grep .; then
        fail "interactive $1 printed errors"
    fi
}

# bash: ~/.bashrc loads the shared layer and gets what zsh has.
# shellcheck disable=SC2016 # expanded by the test shell
output="$(run_shell bash -i -c 'alias gs ll google; type -t y extract web_search; echo "leak=${_dotfiles_shell-}${_dotfiles_shell_dir-}"; case ":$PATH:" in *":$HOME/.local/bin:"*) echo path-ok ;; esac')"
check_stderr bash
for expected in "alias gs='git status'" "alias ll=" "alias google='web_search google'" "path-ok"; do
    grep -Fq -e "$expected" <<<"$output" || fail "interactive bash output lacks: $expected"
done
grep -Fqx "leak=" <<<"$output" || fail "common.sh leaked its helper variables into bash"
[ "$(grep -c '^function$' <<<"$output")" = 3 ] || fail "shared functions not defined in bash"

# zsh: load the shared layer the way ~/.zshrc does, after compinit (-u: CI
# runners have completion directories compinit considers insecure and would ask about).
if command -v zsh >/dev/null 2>&1; then
    # shellcheck disable=SC2016 # expanded by the test shell
    output="$(run_shell zsh -f -i -c 'autoload -Uz compinit && compinit -u -D; source ~/.config/shell/common.sh; alias gs ll; whence -w y extract; echo "leak=${_dotfiles_shell-}${_dotfiles_shell_dir-}"')"
    check_stderr zsh
    for expected in "gs='git status'" "y: function" "extract: function" "leak="; do
        grep -Fqx -e "$expected" <<<"$output" || fail "interactive zsh output lacks: $expected"
    done
    zsh -n "$SOURCE_ROOT/zsh/.zshrc" || fail "zsh/.zshrc does not parse"
else
    echo "zsh not installed; skipping the zsh checks."
fi

echo "Default profile test passed."
