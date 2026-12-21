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
mkdir -p "$HOME/.codex"
echo '# My instructions' >"$HOME/.codex/AGENTS.md"
printf '[pull]\n\trebase = true\n' >"$HOME/.config/git/config"
cp -R "$HOME" "$tmp/original"

fail() { echo "FAIL: $*" >&2; exit 1; }
bootstrap() {
    local profile="$1"
    shift
    DOTFILES_PROFILE="$profile" bash "$root/bootstrap.sh" "$@" >"$tmp/log" 2>&1 || { cat "$tmp/log" >&2; return 1; }
}
snapshot() {
    python3 -B "$root/scripts/snapshot-home.py" --hash "$HOME"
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
[[ $HOME/.codex/AGENTS.md -ef $root/ai/.agents/instructions.md ]] || fail "lost agent instructions on profile switch"
cmp "$HOME/.config/nvim/init.lua" "$tmp/original/.config/nvim/init.lua"
[[ ! -L $HOME/.gitconfig && ! -L $HOME/.tmux.conf ]] || fail "default leftover"
[[ -L $HOME/.config/shell/blesh.sh ]] || fail "missing ble.sh module"
# Older installations folded all of starship into one link. The default
# profile must release it, including when a failed switch gets retried.
starship="$HOME/.config/starship"
[[ ! -L $starship && -L $starship/dotfiles.toml ]] || fail "expected an individual Starship link"
rm "$starship/dotfiles.toml"
rmdir "$starship"
ln -s "$root/omarchy/.config/starship" "$starship"
before=$(snapshot)
if PATH="$tmp/bin:$PATH" bootstrap default 2>/dev/null; then fail "reverse migration failure ignored"; fi
[[ $(snapshot) == "$before" ]] || fail "rollback lost folded directory"
bootstrap default
[[ ! -L $starship && ! -e $starship ]] || fail "folded Starship directory left behind"
mkdir "$tmp/foreign-starship"
ln -s "$tmp/foreign-starship" "$starship"
bootstrap default
[[ $(readlink "$starship") == "$tmp/foreign-starship" ]] || fail "foreign directory link changed"
rm "$starship"
cmp "$HOME/.config/git/config" "$tmp/original/.config/git/config"
cmp "$HOME/.config/git/ignore" "$tmp/original/.config/git/ignore"
[[ ! -e $HOME/.config/shell/personal.sh ]] || fail "Omarchy leftover"
bootstrap omarchy
before=$(snapshot)
bootstrap omarchy
[[ $(snapshot) == "$before" ]] || fail "restow was not idempotent"

# Repair partial blocks and recognize includes written by older releases.
sed '/source .*personal.sh/d' "$HOME/.bashrc" >"$tmp/bashrc"
mv "$tmp/bashrc" "$HOME/.bashrc"
sed '/path = dotfiles.gitconfig/d' "$HOME/.config/git/config" >"$tmp/config"
mv "$tmp/config" "$HOME/.config/git/config"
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
for path in .bashrc .config/git/config .config/git/ignore .config/shell/local.sh .config/nvim/init.lua .codex/AGENTS.md; do
    cmp "$HOME/$path" "$tmp/original/$path"
done
[[ -z $(find "$HOME" -type l) ]] || fail "managed links left after uninstall"
before=$(snapshot)
bootstrap omarchy --uninstall-omarchy
[[ $(snapshot) == "$before" ]] || fail "uninstall was not idempotent"

# Keep a recorded backup while a replacement occupies the path. Restore it
# even if the original managed link has gone, and only on a real uninstall.
bootstrap omarchy
ignore="$HOME/.config/git/ignore"
rm "$ignore"
echo 'user replacement' >"$ignore"
bootstrap omarchy --uninstall-omarchy
[[ $(cat "$ignore") == 'user replacement' ]] || fail "user file overwritten"
rm "$ignore"
ln -s unrelated "$ignore"
bootstrap omarchy --uninstall-omarchy
[[ $(readlink "$ignore") == unrelated ]] || fail "foreign dangling link overwritten"
rm "$ignore"
before=$(snapshot)
bootstrap omarchy --uninstall-omarchy --dry-run
[[ $(snapshot) == "$before" ]] || fail "preview restored a missing target"
bootstrap omarchy --uninstall-omarchy
cmp "$ignore" "$tmp/original/.config/git/ignore"
[[ ! -e $HOME/.local/state/dotfiles/backups.json ]] || fail "restored backup record left behind"

# Switch directly after a move, with no intermediate restow. Only stale
# Omarchy links identify the previous profile when detaching the Git include.
export HOME="$tmp/relocated"
mkdir -p "$HOME/.config/git" "$HOME/.config/shell"
printf '\n# Added by the dotfiles repo (install/omarchy-config.sh).\n[include]\n\tpath = dotfiles.gitconfig\n' >"$HOME/.config/git/config"
for path in .config/starship .config/ripgreprc .config/shell/personal.sh; do
    ln -s "$tmp/moved/omarchy/$path" "$HOME/$path"
done
bootstrap default
[[ ! -L $HOME/.config/starship && ! -L $HOME/.config/shell/personal.sh ]] || fail "stale Omarchy link left behind"
[[ $HOME/.config/ripgreprc -ef $root/bash/.config/ripgreprc ]] || fail "shared link not migrated"
[[ ! -s $HOME/.config/git/config ]] || fail "stale Omarchy Git include left behind"

export HOME="$tmp/relocated-default"
mkdir -p "$HOME/.config"
ln -s "$tmp/moved/bash/.bashrc" "$HOME/.bashrc"
ln -s "$tmp/moved/bash/.config/ripgreprc" "$HOME/.config/ripgreprc"
bootstrap omarchy
[[ -f $HOME/.bashrc && ! -L $HOME/.bashrc ]] || fail "stale default bashrc left behind"
[[ $HOME/.config/ripgreprc -ef $root/omarchy/.config/ripgreprc ]] || fail "stale shared link left behind"

# Omarchy ships agent links to a shared file outside the dotfiles repo.
export HOME="$tmp/agent-links"
mkdir -p "$HOME/.agents" "$HOME/.claude"
shared="$HOME/.agents/AGENTS.md"
agent="$HOME/.claude/CLAUDE.md"
echo '# Original instructions' >"$shared"
ln -s "$shared" "$agent"
before=$(snapshot)
if bootstrap default 2>/dev/null; then fail "default profile adopted Omarchy agent link"; fi
grep -Fq "Unmanaged link at $agent" "$tmp/log" || fail "unexpected default profile failure"
[[ $(snapshot) == "$before" ]] || fail "default profile changed agent files"
if PATH="$tmp/bin:$PATH" bootstrap omarchy 2>/dev/null; then fail "Stow failure ignored"; fi
grep -Fq 'exit status 42' "$tmp/log" || fail "Stow stub not reached for agent links"
[[ $(snapshot) == "$before" ]] || fail "agent link rollback changed HOME"
bootstrap omarchy
[[ $agent -ef $root/ai/.agents/instructions.md ]] || fail "agent link not migrated"
grep -Fq '.agents/AGENTS.md' "$agent" || fail "missing Omarchy instructions reference"
[[ $(cat "$shared") == '# Original instructions' ]] || fail "local instructions changed"
echo '# Updated instructions' >"$shared"
bootstrap omarchy
bootstrap omarchy --uninstall-omarchy
[[ $(readlink "$agent") == "$shared" && $(cat "$shared") == '# Updated instructions' ]] || fail "agent instructions not restored"
rm "$agent"
ln -s "$HOME/custom.md" "$agent"
if bootstrap omarchy 2>/dev/null; then fail "accepted unrelated agent link"; fi

# Lexically collapsing jump/.. would incorrectly point back to ~/.agents.
rm "$agent"
mkdir -p "$tmp/other/child"
echo '# Other instructions' >"$tmp/other/AGENTS.md"
ln -s "$tmp/other/child" "$HOME/.agents/jump"
ln -s "$HOME/.agents/jump/../AGENTS.md" "$agent"
before=$(snapshot)
if bootstrap omarchy 2>/dev/null; then fail "adopted link through unrelated directory"; fi
grep -Fq "Unmanaged link at $agent" "$tmp/log" || fail "unexpected agent link failure"
[[ $(snapshot) == "$before" ]] || fail "changed unrelated agent link"

echo "Omarchy lifecycle checks passed."
