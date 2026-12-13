#!/bin/bash
# Migration, rollback, repair and removal against a temporary home.
set -euo pipefail
if [[ ${DOTFILES_TEST_CLEAN-} != 1 ]]; then
    exec env -i DOTFILES_TEST_CLEAN=1 PATH="$PATH" USER="${USER:-test}" TMPDIR="${TMPDIR:-/tmp}" bash "$0"
fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" ONLY_STOW=1 SKIP_GIT_CONFIG=1 SKIP_SHELL=1 AUTO_INSTALL_STOW=0
mkdir -p "$HOME/.config/"{git,nvim,shell} "$tmp/bin"
echo '# original bash' >"$HOME/.bashrc"
echo 'original nvim' >"$HOME/.config/nvim/init.lua"
echo 'my-ignore' >"$HOME/.config/git/ignore"
echo '# local overrides' >"$HOME/.config/shell/local.sh"
printf '[pull]\n\trebase = true\n' >"$HOME/.config/git/config"
cp -R "$HOME" "$tmp/original"

fail() { echo "FAIL: $*" >&2; exit 1; }
bootstrap() {
    local profile="$1"
    shift
    DOTFILES_PROFILE="$profile" bash "$root/bootstrap.sh" "$@" >"$tmp/log" 2>&1 || { cat "$tmp/log" >&2; return 1; }
}
snapshot() {
    (cd "$HOME" && find . -type l -printf '%p -> %l\n' -o -type f -exec sha256sum {} + | sort)
}

# Validation and preview must leave HOME intact.
bootstrap omarchy --dry-run
if XDG_CONFIG_HOME="$tmp/custom" bootstrap omarchy 2>/dev/null; then fail "accepted unsupported config root"; fi
diff -r "$tmp/original" "$HOME"
ln -s unrelated "$HOME/.config/shell/personal.sh"
if bootstrap omarchy 2>/dev/null; then fail "overwrote a foreign link"; fi
[[ $(readlink "$HOME/.config/shell/personal.sh") == unrelated ]] || fail "foreign link lost"
rm "$HOME/.config/shell/personal.sh"
diff -r "$tmp/original" "$HOME"

# Inject failure after the real Stow has written its links.
export STOW_BIN
STOW_BIN=$(command -v stow)
cat >"$tmp/bin/stow" <<'STUB'
#!/bin/bash
"$STOW_BIN" "$@" || exit 1
[[ $1 == -n ]] || exit 42
STUB
chmod +x "$tmp/bin/stow"
if PATH="$tmp/bin:$PATH" bootstrap omarchy 2>/dev/null; then fail "Stow failure ignored"; fi
grep -q '42' "$tmp/log" || fail "Stow stub not reached"
diff -r "$tmp/original" "$HOME"

bootstrap default
[[ -L $HOME/.bashrc && -L $HOME/.config/nvim ]] || fail "default profile missing"
before=$(snapshot)
if PATH="$tmp/bin:$PATH" bootstrap omarchy 2>/dev/null; then fail "migration failure ignored"; fi
[[ $(snapshot) == "$before" ]] || fail "failed migration changed HOME"
bootstrap omarchy
grep -q 'original bash' "$HOME/.bashrc" || fail "bash backup not restored"
cmp "$HOME/.config/nvim/init.lua" "$tmp/original/.config/nvim/init.lua"
[[ ! -L $HOME/.gitconfig && ! -L $HOME/.tmux.conf ]] || fail "default leftover"
[[ -L $HOME/.config/shell/blesh.sh ]] || fail "missing ble.sh module"
bootstrap default
cmp "$HOME/.config/git/config" "$tmp/original/.config/git/config"
cmp "$HOME/.config/git/ignore" "$tmp/original/.config/git/ignore"
[[ ! -e $HOME/.config/shell/personal.sh ]] || fail "Omarchy leftover"
bootstrap omarchy
before=$(snapshot)
bootstrap omarchy
[[ $(snapshot) == "$before" ]] || fail "restow was not idempotent"

# Repair partial blocks and recognize includes written by older releases.
sed -i '/source .*personal.sh/d' "$HOME/.bashrc"
sed -i '/path = dotfiles.gitconfig/d' "$HOME/.config/git/config"
bootstrap omarchy
[[ $(snapshot) == "$before" ]] || fail "hook repair failed"
cp "$tmp/original/.config/git/config" "$HOME/.config/git/config"
printf '\n# Added by the dotfiles repo (install/omarchy-config.sh).\n[include]\n\tpath = dotfiles.gitconfig\n' >>"$HOME/.config/git/config"
before=$(snapshot)
bootstrap omarchy
[[ $(snapshot) == "$before" ]] || fail "valid legacy include was rewritten"

# Reject malformed Git files before changing anything. Never write through
# symlinks, even if they point outside the temporary home.
mv "$HOME/.config/git/config" "$tmp/real"
echo '[broken' >"$HOME/.config/git/config"
bad=$(snapshot)
if bootstrap omarchy 2>/dev/null; then fail "malformed config accepted"; fi
[[ $(snapshot) == "$bad" ]] || fail "malformed config modified"
rm "$HOME/.config/git/config"
echo '# external' >"$tmp/external"
ln -s "$tmp/external" "$HOME/.config/git/config"
bootstrap omarchy
[[ $(cat "$tmp/external") == '# external' ]] || fail "external file changed"
rm "$HOME/.config/git/config"
mv "$tmp/real" "$HOME/.config/git/config"

bootstrap omarchy --uninstall-omarchy --dry-run
[[ $(snapshot) == "$before" ]] || fail "uninstall preview changed files"
bootstrap omarchy --uninstall-omarchy
for path in .bashrc .config/git/config .config/git/ignore .config/shell/local.sh .config/nvim/init.lua; do
    cmp "$HOME/$path" "$tmp/original/$path"
done
[[ -z $(find "$HOME" -type l) ]] || fail "managed links left after uninstall"
before=$(snapshot)
bootstrap omarchy --uninstall-omarchy
[[ $(snapshot) == "$before" ]] || fail "uninstall was not idempotent"

echo "Omarchy lifecycle checks passed."
