#!/bin/bash

# Check the Omarchy profile in a throwaway HOME with a fake Omarchy layout:
# Omarchy's own files must stay in place (only gaining one include each), the
# default-profile configs must not be stowed, a second run must change
# nothing, and an interactive bash must load the personal layer cleanly.

set -e
set -o pipefail

# Keep the caller's XDG paths, skip flags and interactive settings out of fixtures.
if [[ ${DOTFILES_TEST_CLEAN-} != 1 ]]; then
    exec env -i DOTFILES_TEST_CLEAN=1 PATH="$PATH" TERM="${TERM:-dumb}" TMPDIR="${TMPDIR:-/tmp}" \
        HOME="$HOME" USER="${USER:-test}" bash "$0"
fi

SOURCE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-omarchy-profile.XXXXXX")"
TEST_HOME="$TEST_ROOT/home"
FAKE_OMARCHY="$TEST_ROOT/omarchy"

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

# Fake Omarchy: a default bash rc, its ~/.bashrc, git config (including gh
# credentials), nvim, and tmux.
mkdir -p "$FAKE_OMARCHY/default/bash" "$TEST_HOME/.config/git" "$TEST_HOME/.config/nvim" "$TEST_HOME/.config/tmux" "$TEST_HOME/.cargo/bin" "$TEST_ROOT/bin"
cat >"$FAKE_OMARCHY/default/bash/rc" <<'EOF'
alias g='git'
ga() { echo "omarchy worktree"; }
ssh() { echo "native ssh"; command ssh "$@"; }
EOF
cat >"$TEST_HOME/.bashrc" <<'EOF'
[[ $- != *i* ]] && return
source "$OMARCHY_PATH/default/bash/rc"
# Add your own exports, aliases, and functions here.
EOF
cat >"$TEST_HOME/.config/git/config" <<'EOF'
[init]
	defaultBranch = master
[pull]
	rebase = true
[credential "https://github.com"]
	helper = !/usr/bin/gh auth git-credential
EOF
echo "-- omarchy nvim" >"$TEST_HOME/.config/nvim/init.lua"
echo "# omarchy tmux" >"$TEST_HOME/.config/tmux/tmux.conf"
mkdir -p "$TEST_HOME/.config/opencode"
echo '{}' >"$TEST_HOME/.config/opencode/opencode.json"
cp "$TEST_HOME/.bashrc" "$TEST_ROOT/bashrc.orig"

# Stub gh: install/git-config.sh must leave Omarchy's global gh helper alone
# and must not invoke `gh auth setup-git` against ~/.gitconfig.local.
cat >"$TEST_ROOT/bin/gh" <<EOF
#!/bin/bash
echo "gh \$*" >>"$TEST_ROOT/gh.calls"
exit 0
EOF
chmod +x "$TEST_ROOT/bin/gh"

run_bootstrap() {
    HOME="$TEST_HOME" \
    XDG_CONFIG_HOME="$TEST_HOME/.config" \
    OMARCHY_PATH="$FAKE_OMARCHY" \
    PATH="$TEST_ROOT/bin:$PATH" \
    DOTFILES_PROFILE=omarchy \
    ONLY_STOW=1 \
    SKIP_GIT_SIGNING=1 \
    bash "$SOURCE_ROOT/bootstrap.sh" >"$TEST_ROOT/bootstrap.log" 2>&1 \
        || { cat "$TEST_ROOT/bootstrap.log"; fail "bootstrap exited with an error"; }
}

snapshot() {
    python3 -B "$SOURCE_ROOT/scripts/snapshot-home.py" "$TEST_HOME"
}

run_bootstrap
grep -q "(omarchy profile)" "$TEST_ROOT/bootstrap.log" || fail "bootstrap did not select the omarchy profile"
grep -q "Skipping default shell\|Changing default shell" "$TEST_ROOT/bootstrap.log" && fail "default-shell.sh ran"

# Omarchy-owned files stay real files; default-profile configs are not stowed.
[ -f "$TEST_HOME/.bashrc" ] && [ ! -L "$TEST_HOME/.bashrc" ] || fail "HOME/.bashrc was replaced"
head -n 3 "$TEST_HOME/.bashrc" | cmp -s - "$TEST_ROOT/bashrc.orig" || fail "Omarchy's ~/.bashrc content changed"
[ "$(cat "$TEST_HOME/.config/nvim/init.lua")" = "-- omarchy nvim" ] || fail "Omarchy's nvim config changed"
[ ! -L "$TEST_HOME/.config/nvim" ] || fail "HOME/.config/nvim was stowed"
[ ! -L "$TEST_HOME/.config/tmux/tmux.conf" ] || fail "tmux.conf was stowed"
for file in .zshrc .zlogin .tmux.conf .gitconfig .bash_aliases .vimrc; do
    [ ! -e "$TEST_HOME/$file" ] && [ ! -L "$TEST_HOME/$file" ] || fail "HOME/$file should not exist in the omarchy profile"
done

# Overlays are stowed into real ~/.config subdirectories (never folded into the
# repository) and hooked in exactly once.
for dir in .config/git .config/shell .config/starship .config/atuin; do
    [ -d "$TEST_HOME/$dir" ] && [ ! -L "$TEST_HOME/$dir" ] || fail "HOME/$dir was folded into a symlink"
done
[ -L "$TEST_HOME/.config/shell/personal.sh" ] && [ -f "$TEST_HOME/.config/shell/personal.sh" ] || fail "personal.sh not stowed"
[ -L "$TEST_HOME/.config/shell/aliases-common.sh" ] && [ -f "$TEST_HOME/.config/shell/aliases-common.sh" ] || fail "aliases-common.sh not stowed"
[ -L "$TEST_HOME/.config/shell/ssh-theme.sh" ] && [ -f "$TEST_HOME/.config/shell/ssh-theme.sh" ] || fail "ssh-theme.sh not stowed"
[ -L "$TEST_HOME/.config/atuin/config.toml" ] && [ -f "$TEST_HOME/.config/atuin/config.toml" ] || fail "atuin config.toml not stowed"
[ -L "$TEST_HOME/.config/ripgreprc" ] && [ -f "$TEST_HOME/.config/ripgreprc" ] || fail "ripgreprc not stowed"
[ -L "$TEST_HOME/.config/git/dotfiles.gitconfig" ] && [ -f "$TEST_HOME/.config/git/dotfiles.gitconfig" ] || fail "dotfiles.gitconfig not stowed"
[ -L "$TEST_HOME/.config/starship/dotfiles.toml" ] && [ -f "$TEST_HOME/.config/starship/dotfiles.toml" ] || fail "starship prompt config not stowed"
[ ! -e "$TEST_HOME/.config/starship.toml" ] || fail "Omarchy's ~/.config/starship.toml was replaced"
grep -q node_modules "$TEST_HOME/.config/git/ignore" || fail "HOME/.config/git/ignore does not resolve to the global ignore list"
[ "$(grep -c '>>> dotfiles personal layer >>>' "$TEST_HOME/.bashrc")" = 1 ] || fail "personal layer hook missing from ~/.bashrc"
[ "$(grep -c 'path = dotfiles.gitconfig' "$TEST_HOME/.config/git/config")" = 1 ] || fail "git include missing"
[ ! -e "$TEST_ROOT/gh.calls" ] || fail "install/git-config.sh called gh auth setup-git despite Omarchy's global gh helper"

# The overlay shares the default profile's guide without taking over agent state.
for file in .agents/instructions.md .claude/CLAUDE.md .codex/AGENTS.md \
    .copilot/copilot-instructions.md .gemini/AGENTS.md .config/opencode/AGENTS.md; do
    [ ! -L "$TEST_HOME/${file%/*}" ] || fail "HOME/${file%/*} was folded into the repository"
    [ "$TEST_HOME/$file" -ef "$SOURCE_ROOT/ai/.agents/instructions.md" ] || fail "wrong instructions for $file"
done
[ "$(cat "$TEST_HOME/.config/opencode/opencode.json")" = '{}' ] || fail "OpenCode settings changed"

# Git resolves the overlay on top of Omarchy's values.
git_get() {
    HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" GIT_CONFIG_NOSYSTEM=1 git config --global --includes --get "$1"
}
[ "$(git_get init.defaultBranch)" = main ] || fail "overlay does not override init.defaultBranch"
[ "$(git_get pull.rebase)" = true ] || fail "Omarchy's pull.rebase was lost"
[ "$(git_get core.pager)" = delta ] || fail "delta pager not configured"
[ "$(git_get merge.conflictstyle)" = zdiff3 ] || fail "merge.conflictstyle not zdiff3"
[ -n "$(git_get user.email)" ] || fail "identity not included from dotfiles.gitconfig"
[ -z "$(git_get core.editor || true)" ] || fail "default-profile git settings leaked into the overlay"

# Second run: nothing changes, no backups.
before="$(snapshot)"
run_bootstrap
after="$(snapshot)"
[ "$before" = "$after" ] || { diff <(echo "$before") <(echo "$after") || true; fail "second run changed HOME"; }
if grep -q . < <(find "$TEST_HOME" -name '*.backup.*'); then
    fail "second run created backups"
fi

# Interactive bash loads Omarchy's rc, then the personal layer, without errors,
# keeps Omarchy's names, adds ~/.cargo/bin to PATH, sets RIPGREP_CONFIG_PATH,
# sources optional local.sh, and honors DOTFILES_STARSHIP=0.
echo 'export DOTFILES_LOCAL_TEST=loaded' >"$TEST_HOME/.config/shell/local.sh"
# shellcheck disable=SC2016 # expanded by the test shell
output="$(HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_BLESH=0 \
    bash -i -c 'alias g gs ll; type -t y extract web_search ssh; ga; echo "starship=$STARSHIP_CONFIG"; echo "rg=$RIPGREP_CONFIG_PATH"; echo "local=$DOTFILES_LOCAL_TEST"; case ":$PATH:" in *":$HOME/.cargo/bin:"*) echo cargo-path-ok ;; esac' 2>"$TEST_ROOT/stderr" </dev/null)"
rm -f "$TEST_HOME/.config/shell/local.sh"
grep -v -e 'cannot set terminal process group' -e 'no job control' -e "stty: 'standard input'" "$TEST_ROOT/stderr" | grep . && fail "interactive bash printed errors"
for expected in \
    "alias g='git'" "alias gs='git status'" "alias ll=" "omarchy worktree" \
    "starship=$TEST_HOME/.config/starship/dotfiles.toml" \
    "rg=$TEST_HOME/.config/ripgreprc" \
    "local=loaded" \
    "cargo-path-ok"; do
    grep -Fq "$expected" <<<"$output" || fail "interactive bash output lacks: $expected"
done
[ "$(grep -c '^function$' <<<"$output")" = 4 ] || fail "personal functions (including ssh wrapper) not defined"

# ssh-theme.sh validates hex colors and preserves exit code on non-TTY / TMUX / disabled calls.
SSH_BIN="$TEST_ROOT/ssh-bin"
mkdir -p "$SSH_BIN"
cat >"$SSH_BIN/ssh" <<'EOF'
#!/bin/bash
printf 'stub-ssh:%s\n' "$*"
exit 42
EOF
chmod +x "$SSH_BIN/ssh"
PATH="$SSH_BIN:$PATH" bash -c '
    source "$1"
    _dotfiles_ssh_valid_hex "#1a2B3c" || exit 1
    _dotfiles_ssh_valid_hex "#12345" && exit 1
    _dotfiles_ssh_valid_hex "red;evil" && exit 1
    out="$(ssh -V)" && exit 1
    rc=$?
    [ "$rc" -eq 42 ] || exit 1
    [ "$out" = "stub-ssh:-V" ] || exit 1
' _ "$SOURCE_ROOT/bash/.config/shell/ssh-theme.sh" || fail "ssh-theme.sh checks failed"

# Re-sourcing the layer must not wrap itself. Even when tinting is disabled
# the native function runs, with arguments and exit status unchanged.
# shellcheck disable=SC2016
native="$(HOME="$TEST_HOME" OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_BLESH=0 PATH="$SSH_BIN:$PATH" \
    bash -ic 'source ~/.config/shell/personal.sh; SSH_THEME_ENABLED=0 ssh -V; echo "rc=$?"' 2>/dev/null </dev/null)"
[[ $native == $'native ssh\nstub-ssh:-V\nrc=42' ]] || fail "Omarchy SSH forwarding failed"

# Interrupting ssh with Ctrl-C in an interactive PTY must still emit OSC 110
# reset, return 130, and restore any pre-existing INT trap.
if command -v python3 >/dev/null 2>&1; then
    cat >"$SSH_BIN/ssh" <<'EOF'
#!/bin/bash
printf 'READY\n'
exec sleep 30
EOF
    chmod +x "$SSH_BIN/ssh"
    # Exercise ble.sh and Starship integration in a PTY without installing
    # an AUR package. Substitute the fixture path in a private module copy.
    ble="$TEST_ROOT/ble.sh"
    cat >"$ble" <<'BLE'
[[ $1 == --attach=none ]] || return 1
BLE_VERSION=0.4.0
ble-attach() { echo "BLE ATTACHED"; }
BLE
    cat >"$SSH_BIN/pacman" <<'STUB'
#!/bin/bash
echo 'ble.sh is owned by blesh-git 0.4.0-1'
STUB
    cat >"$SSH_BIN/starship" <<'STUB'
#!/bin/bash
echo 'echo "STARSHIP REHOOKED"'
STUB
    chmod +x "$SSH_BIN/pacman" "$SSH_BIN/starship"
    sed "s|/usr/share/blesh/ble.sh|$ble|g" "$SOURCE_ROOT/omarchy/.config/shell/blesh.sh" >"$TEST_ROOT/blesh.sh"
    mv -f "$TEST_ROOT/blesh.sh" "$TEST_HOME/.config/shell/blesh.sh"
    pty_out="$(HOME="$TEST_HOME" OMARCHY_PATH="$FAKE_OMARCHY" python3 - "$TEST_HOME/.bashrc" "$SSH_BIN" <<'PY'
import os, pty, select, sys, time
script, stub_bin = sys.argv[1], sys.argv[2]
pid, master = pty.fork()
if pid == 0:
    os.environ["PATH"] = f"{stub_bin}:{os.environ['PATH']}"
    os.environ.pop("TMUX", None)
    os.execvp("bash", [
        "bash", "--norc", "--noprofile", "-i", "-c",
        f'starship_precmd() {{ :; }}; source "{script}"; trap "echo OLD_TRAP" INT; ssh demo.example; echo "RC=$? AFTER_TRAP=$(trap -p INT)"',
    ])
buf = b""
deadline = time.time() + 5
sent_ctrl_c = False
while time.time() < deadline:
    r, _, _ = select.select([master], [], [], 0.1)
    if r:
        try:
            chunk = os.read(master, 4096)
        except OSError:
            break
        if not chunk:
            break
        buf += chunk
        if not sent_ctrl_c and b"READY" in buf:
            os.write(master, b"\x03")
            sent_ctrl_c = True
    else:
        wpid, _ = os.waitpid(pid, os.WNOHANG)
        if wpid == pid:
            break
os.close(master)
try:
    os.waitpid(pid, 0)
except ChildProcessError:
    pass
sys.stdout.buffer.write(buf)
PY
    )"
    grep -Fq $'\033]10;#f8e7e7\033\\' <<<"$pty_out" || fail "PTY ssh did not emit OSC 10 tint"
    grep -Fq $'\033]110\033\\' <<<"$pty_out" || fail "Ctrl-C during PTY ssh did not emit OSC 110 reset"
    grep -Fq "native ssh" <<<"$pty_out" || fail "tint bypassed native ssh"
    grep -Fq "BLE ATTACHED" <<<"$pty_out" || fail "ble.sh failed to attach"
    grep -Fq "STARSHIP REHOOKED" <<<"$pty_out" || fail "Starship was not reinitialized"
    grep -Fq "RC=130" <<<"$pty_out" || fail "Ctrl-C during PTY ssh did not preserve exit code 130"
    grep -Fq "OLD_TRAP" <<<"$pty_out" || fail "Ctrl-C during PTY ssh did not restore pre-existing INT trap"
fi

# Nested shell with DOTFILES_STARSHIP=0 reverts STARSHIP_CONFIG back to Omarchy's default.
# shellcheck disable=SC2016 # expanded by the test shell
nested_starship="$(HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_BLESH=0 \
    STARSHIP_CONFIG="$TEST_HOME/.config/starship/dotfiles.toml" DOTFILES_STARSHIP=0 \
    bash -i -c 'echo "starship=${STARSHIP_CONFIG:-<unset>}"' 2>/dev/null </dev/null)"
grep -Fqx "starship=<unset>" <<<"$nested_starship" || fail "DOTFILES_STARSHIP=0 did not unset inherited STARSHIP_CONFIG"

# pacman_install delegates to `omarchy pkg add` on Omarchy without running pacman -Syu.
cat >"$TEST_ROOT/bin/omarchy" <<EOF
#!/bin/bash
echo "omarchy \$*" >>"$TEST_ROOT/omarchy.calls"
EOF
chmod +x "$TEST_ROOT/bin/omarchy"
PATH="$TEST_ROOT/bin:$PATH" OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_PROFILE=omarchy \
    bash -c 'source "$1"; pacman_install rustup azure-cli' _ "$SOURCE_ROOT/install/lib/helpers.sh"
grep -Fqx "omarchy pkg add rustup azure-cli" "$TEST_ROOT/omarchy.calls" || fail "pacman_install did not delegate to omarchy pkg add"

# Empty npm-globals list skips mise install and removes any stale conf.d file.
cat >"$TEST_ROOT/bin/mise" <<EOF
#!/bin/bash
echo "mise \$*" >>"$TEST_ROOT/mise.calls"
exit 1
EOF
chmod +x "$TEST_ROOT/bin/mise"
mkdir -p "$TEST_HOME/.config/mise/conf.d"
echo "[tools]" >"$TEST_HOME/.config/mise/conf.d/npm-globals.toml"
HOME="$TEST_HOME" PATH="$TEST_ROOT/bin:$PATH" \
    bash -c 'source "$1"; mise_install_npm_tools npm-globals' _ "$SOURCE_ROOT/install/lib/helpers.sh" <<'EOF'
# comment only
EOF
[ ! -e "$TEST_HOME/.config/mise/conf.d/npm-globals.toml" ] || fail "empty mise_install_npm_tools did not clean up stale conf.d file"
[ ! -e "$TEST_ROOT/mise.calls" ] || fail "empty mise_install_npm_tools invoked mise"

# Live folded directory symlinks (from older bootstraps) unfold cleanly without
# moving files out of the repository.
UNFOLD_HOME="$TEST_ROOT/unfold-home"
mkdir -p "$UNFOLD_HOME/.config"
ln -s "$SOURCE_ROOT/omarchy/.config/shell" "$UNFOLD_HOME/.config/shell"
ln -s "$SOURCE_ROOT/omarchy/.config/starship" "$UNFOLD_HOME/.config/starship"
HOME="$UNFOLD_HOME" XDG_CONFIG_HOME="$UNFOLD_HOME/.config" DOTFILES_PROFILE=omarchy \
    ONLY_STOW=1 SKIP_GIT_CONFIG=1 SKIP_OMARCHY_CONFIG=1 \
    bash "$SOURCE_ROOT/bootstrap.sh" >"$TEST_ROOT/unfold.log" 2>&1 \
    || { cat "$TEST_ROOT/unfold.log"; fail "unfold bootstrap failed"; }
for dir in .config/shell .config/starship; do
    [ -d "$UNFOLD_HOME/$dir" ] && [ ! -L "$UNFOLD_HOME/$dir" ] || fail "live folded symlink $dir was not unfolded"
done
[ -f "$SOURCE_ROOT/omarchy/.config/shell/personal.sh" ] || fail "unfolding touched personal.sh in the repo"
[ -f "$SOURCE_ROOT/omarchy/.config/starship/dotfiles.toml" ] || fail "unfolding touched dotfiles.toml in the repo"

# Lazy bash-completion caches by exact binary mtime: 0 tool forks on cache hit,
# and refreshes automatically when the binary timestamp changes in either
# direction (including an upgraded package with an older build timestamp).
LAZY_BIN="$TEST_ROOT/lazy-bin"
mkdir -p "$LAZY_BIN"
cat >"$LAZY_BIN/fakekubectl" <<EOF
#!/bin/bash
echo "run" >>"$TEST_ROOT/fakekubectl.runs"
echo "# fakekubectl completion"
EOF
chmod +x "$LAZY_BIN/fakekubectl"
touch -d "2026-01-10 00:00:00 UTC" "$LAZY_BIN/fakekubectl"
XDG_DATA_HOME="$TEST_ROOT/xdg-data" PATH="$LAZY_BIN:$PATH" \
    bash -c '
        source "$1"
        _completion_loader() { :; }
        _dotfiles_lazy_bash_completion fakekubectl fakekubectl completion bash
        _dotfiles_lazy_bash_completion fakekubectl fakekubectl completion bash
    ' _ "$SOURCE_ROOT/bash/.config/shell/functions.sh"
[ "$(wc -l <"$TEST_ROOT/fakekubectl.runs")" -eq 1 ] || fail "lazy completion did not hit cache on second call"
[ -s "$TEST_ROOT/xdg-data/bash-completion/completions/fakekubectl" ] || fail "lazy completion file missing"
touch -d "2026-01-20 00:00:00 UTC" "$LAZY_BIN/fakekubectl"
XDG_DATA_HOME="$TEST_ROOT/xdg-data" PATH="$LAZY_BIN:$PATH" \
    bash -c '
        source "$1"
        _completion_loader() { :; }
        _dotfiles_lazy_bash_completion fakekubectl fakekubectl completion bash
    ' _ "$SOURCE_ROOT/bash/.config/shell/functions.sh"
[ "$(wc -l <"$TEST_ROOT/fakekubectl.runs")" -eq 2 ] || fail "lazy completion did not refresh after newer binary mtime"
touch -d "2026-01-15 00:00:00 UTC" "$LAZY_BIN/fakekubectl"
XDG_DATA_HOME="$TEST_ROOT/xdg-data" PATH="$LAZY_BIN:$PATH" \
    bash -c '
        source "$1"
        _completion_loader() { :; }
        _dotfiles_lazy_bash_completion fakekubectl fakekubectl completion bash
    ' _ "$SOURCE_ROOT/bash/.config/shell/functions.sh"
[ "$(wc -l <"$TEST_ROOT/fakekubectl.runs")" -eq 3 ] || fail "lazy completion did not refresh after older binary mtime"

# Atuin init cache is bypassed when ATUIN_NOBIND is set, without poisoning the
# cached init used by normal shells.
ATUIN_BIN="$TEST_ROOT/atuin-bin"
mkdir -p "$ATUIN_BIN"
cat >"$ATUIN_BIN/atuin" <<'EOF'
#!/bin/bash
if [[ -n ${ATUIN_NOBIND+x} ]]; then
    echo 'ATUIN_TEST_MODE=nobind'
else
    echo 'ATUIN_TEST_MODE=bound'
fi
EOF
chmod +x "$ATUIN_BIN/atuin"
# shellcheck disable=SC2016 # expanded by the test shell
atuin_bound="$(HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" XDG_CACHE_HOME="$TEST_ROOT/atuin-cache" \
    OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_BLESH=0 bash_preexec_imported=1 PATH="$ATUIN_BIN:$PATH" \
    bash -i -c 'echo "mode=${ATUIN_TEST_MODE:-unset}"' 2>/dev/null </dev/null)"
grep -Fqx "mode=bound" <<<"$atuin_bound" || fail "atuin cached init did not run in normal mode"
# shellcheck disable=SC2016 # expanded by the test shell
atuin_nobind="$(HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" XDG_CACHE_HOME="$TEST_ROOT/atuin-cache" \
    OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_BLESH=0 bash_preexec_imported=1 ATUIN_NOBIND=1 PATH="$ATUIN_BIN:$PATH" \
    bash -i -c 'echo "mode=${ATUIN_TEST_MODE:-unset}"' 2>/dev/null </dev/null)"
grep -Fqx "mode=nobind" <<<"$atuin_nobind" || fail "ATUIN_NOBIND=1 reused cached bound atuin init"
# shellcheck disable=SC2016 # expanded by the test shell
atuin_bound_again="$(HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/.config" XDG_CACHE_HOME="$TEST_ROOT/atuin-cache" \
    OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_BLESH=0 bash_preexec_imported=1 PATH="$ATUIN_BIN:$PATH" \
    bash -i -c 'echo "mode=${ATUIN_TEST_MODE:-unset}"' 2>/dev/null </dev/null)"
grep -Fqx "mode=bound" <<<"$atuin_bound_again" || fail "ATUIN_NOBIND=1 poisoned cached atuin init"

# End-to-end install/omarchy.sh check with stubbed pacman, omarchy, and mise.
STUB_BIN="$TEST_ROOT/installer-bin"
mkdir -p "$STUB_BIN"
cat >"$STUB_BIN/pacman" <<'EOF'
#!/bin/bash
case "$1" in
    -Qq)
        printf '%s\n' stow shellcheck git-delta direnv atuin bash-preexec just hyperfine glow yazi superfile dust procs gping httpie miller xh age duf wakeonlan kubectl helm herdr pi-coding-agent tldr blesh
        ;;
    -Si)
        shift; [ "${1:-}" = "--" ] && shift
        case "$1" in
            bottom)
                printf 'Repository      : extra\nName            : bottom\nConflicts With  : None\n'
                ;;
            conflictpkg)
                printf 'Repository      : omarchy\nName            : conflictpkg\nConflicts With  : other\n                  tldr>=1.0\nReplaces        : None\n\nRepository      : extra\nName            : conflictpkg\nConflicts With  : None\n'
                ;;
            *) exit 1 ;;
        esac
        ;;
    *) exit 1 ;;
esac
EOF
cat >"$STUB_BIN/mise" <<'EOF'
#!/bin/bash
if [ "$1" = "ls" ]; then
    for arg in "$@"; do
        [ "$arg" = "go" ] && { echo '[{"installed":true}]'; exit 0; }
    done
    echo '[]'
    exit 0
fi
exit 1
EOF
cat >"$STUB_BIN/omarchy" <<EOF
#!/bin/bash
echo "omarchy \$*" >>"$TEST_ROOT/installer.calls"
if [ "\$1 \$2 \$3 \$4" = "install ai cli --check" ]; then
    [ "\$5" = "claude" ] && exit 0
    exit 1
fi
exit 0
EOF
cp "$TEST_ROOT/bin/gh" "$STUB_BIN/gh"
chmod +x "$STUB_BIN/pacman" "$STUB_BIN/mise" "$STUB_BIN/omarchy"
HOME="$TEST_HOME" OMARCHY_PATH="$FAKE_OMARCHY" DOTFILES_PROFILE=omarchy \
    EXTRA_TOOLS="conflictpkg" OMARCHY_BLESH=1 PATH="$STUB_BIN:$PATH" \
    bash "$SOURCE_ROOT/install/omarchy.sh" >"$TEST_ROOT/installer.log" 2>&1 \
    || { cat "$TEST_ROOT/installer.log"; fail "install/omarchy.sh stub run failed"; }
grep -Fqx "omarchy pkg add bottom" "$TEST_ROOT/installer.calls" || fail "install/omarchy.sh did not install bottom via omarchy pkg add"
grep -Fq "Skipping conflictpkg (conflicts with installed tldr)." "$TEST_ROOT/installer.log" || fail "install/omarchy.sh did not detect wrapped conflict"
grep -Fqx "omarchy install dev-env bun" "$TEST_ROOT/installer.calls" || fail "install/omarchy.sh did not install missing bun dev-env"
grep -Fqx "omarchy install dev-env go" "$TEST_ROOT/installer.calls" && fail "install/omarchy.sh reinstalled existing go dev-env"
grep -Fqx "omarchy install ai cli codex" "$TEST_ROOT/installer.calls" || fail "install/omarchy.sh did not install codex"
grep -Fqx "omarchy install ai cli copilot" "$TEST_ROOT/installer.calls" || fail "install/omarchy.sh did not install copilot"
grep -Fqx "omarchy install ai cli claude" "$TEST_ROOT/installer.calls" && fail "install/omarchy.sh reinstalled existing claude"
grep -Fqx "omarchy pkg aur accessible" "$TEST_ROOT/installer.calls" || fail "install/omarchy.sh did not check AUR accessibility"
grep -Fqx "omarchy pkg drop blesh" "$TEST_ROOT/installer.calls" && fail "install/omarchy.sh removed blesh before replacement"
grep -Fqx "omarchy pkg aur add blesh-git" "$TEST_ROOT/installer.calls" || fail "install/omarchy.sh did not install blesh-git"

# The prompt configs parse cleanly (when starship is available).
if command -v starship >/dev/null 2>&1; then
    for cfg in "$TEST_HOME/.config/starship/dotfiles.toml" "$SOURCE_ROOT/windows/starship.toml"; do
        XDG_CACHE_HOME="$TEST_ROOT/cache" STARSHIP_CONFIG="$cfg" starship prompt >/dev/null 2>"$TEST_ROOT/starship.err"
        XDG_CACHE_HOME="$TEST_ROOT/cache" STARSHIP_CONFIG="$cfg" starship prompt --right >/dev/null 2>>"$TEST_ROOT/starship.err"
        grep . "$TEST_ROOT/starship.err" && fail "starship reported problems with $cfg"
    done
fi

# Exercise real Omarchy definitions when installed, plus a fixture collision.
if [[ -r /usr/share/omarchy/default/bash/rc ]]; then
    bash "$SOURCE_ROOT/scripts/omarchy-shell.sh" check
fi
echo "alias gs='omarchy-only'" >>"$FAKE_OMARCHY/default/bash/rc"
if OMARCHY_PATH="$FAKE_OMARCHY" bash "$SOURCE_ROOT/scripts/omarchy-shell.sh" check >"$TEST_ROOT/collision" 2>&1; then
    fail "missed alias collision"
fi
grep -Fq "Omarchy alias changed: gs" "$TEST_ROOT/collision" || fail "wrong alias collision diagnostic"
echo "Omarchy profile test passed."
