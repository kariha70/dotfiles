#!/bin/bash
# Keep the real package manager, sudo and user mise data out of every case.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
bin="$tmp/bin"
mkdir -p "$bin" "$tmp/home"
for command in bash dirname uname grep awk jq rm; do
    ln -s "$(type -P "$command")" "$bin/$command"
done
cat >"$bin/pacman" <<'STUB'
#!/bin/bash
case "$1" in
    -Qq)
        [[ $SCENARIO != db-error ]] || exit 1
        echo stow
        echo blesh
        if [[ $SCENARIO != required ]]; then echo git-delta; fi ;;
    -Si)
        [[ $3 != git-delta && $3 != superfile ]] || exit 1
        printf 'Repository : extra\nName : %s\nConflicts With : None\n' "$3" ;;
    *) echo "unexpected pacman $*" >>"$LOG"; exit 1 ;;
esac
STUB
cat >"$bin/omarchy" <<'STUB'
#!/bin/bash
echo "omarchy $*" >>"$LOG"
if [[ $SCENARIO == aur-error && $* == 'pkg aur add blesh-git' ]]; then exit 1; fi
STUB
cat >"$bin/mise" <<'STUB'
#!/bin/bash
echo "mise $*" >>"$LOG"
if [[ $SCENARIO == mise-error ]]; then exit 1; fi
if [[ $1 == ls ]]; then echo '[{"installed":false,"requested_version":"1.23.4"}]'; fi
STUB
cat >"$bin/omarchy-pkg-add-curated" <<'STUB'
#!/bin/bash
echo "curated $*" >>"$LOG"
/bin/ln -s /bin/true "${0%/*}/gh"
STUB
cat >"$bin/sudo" <<'STUB'
#!/bin/bash
echo "sudo $*" >>"$LOG"
exit 1
STUB
chmod +x "$bin"/{pacman,omarchy,mise,omarchy-pkg-add-curated,sudo}
fail() { echo "FAIL: $*" >&2; cat "$tmp/log" "$tmp/output" >&2; exit 1; }
run_installer() {
    local scenario="$1"
    shift
    : >"$tmp/log"
    env -i HOME="$tmp/home" PATH="$bin" LOG="$tmp/log" SCENARIO="$scenario" DOTFILES_PROFILE=omarchy \
        "$@" bash "$root/install/omarchy.sh" >"$tmp/output" 2>&1
}

run_installer normal OMARCHY_GROUPS=development OMARCHY_DEV_ENVS=go || fail "development install"
grep -Fxq 'curated github-cli' "$tmp/log" || fail "missing curated gh"
grep -Fxq 'mise install go' "$tmp/log" || fail "missing pinned runtime install"
if grep -Eq 'dev-env|ai cli|kubectl|helm' "$tmp/log"; then fail "unexpected group or version change"; fi
run_installer normal OMARCHY_GROUPS=kubernetes || fail "Kubernetes install"
[[ $(cat "$tmp/log") == 'omarchy pkg add kubectl helm' ]] || fail "Kubernetes group"
run_installer normal OMARCHY_GROUPS=terminal || fail "optional package failure"
grep -q 'Unavailable: superfile' "$tmp/output" || fail "missing skipped package report"
run_installer normal OMARCHY_GROUPS='' || fail "minimal profile"
[[ ! -s $tmp/log ]] || fail "minimal profile installed optional tools"
if run_installer db-error; then fail "ignored package query error"; fi
if run_installer required; then fail "ignored unavailable required package"; fi
[[ ! -s $tmp/log ]] || fail "changes before required package validation"
if run_installer normal OMARCHY_DEV_ENVS=rust; then fail "allowed unverified Rust installer"; fi
[[ ! -s $tmp/log ]] || fail "changes before runtime validation"
if run_installer mise-error OMARCHY_GROUPS=development; then fail "ignored mise failure"; fi
if grep -q dev-env "$tmp/log"; then fail "mise failure reset a pin"; fi
if run_installer aur-error OMARCHY_BLESH=1; then fail "ignored failed AUR replacement"; fi
if grep -q 'pkg drop' "$tmp/log"; then fail "removed working ble.sh"; fi

: >"$tmp/log"
env -i HOME="$tmp/home" PATH="$bin" DOTFILES_PROFILE=omarchy LOG="$tmp/log" SCENARIO=preview \
    OMARCHY_GROUPS='kubernetes' bash "$root/bootstrap.sh" --dry-run SKIP_STOW=1 >"$tmp/output" 2>&1 && fail "unexpected argument accepted"
env -i HOME="$tmp/home" PATH="$bin" DOTFILES_PROFILE=omarchy LOG="$tmp/log" SCENARIO=preview \
    OMARCHY_GROUPS='kubernetes' SKIP_STOW=1 SKIP_OMARCHY_CONFIG=1 bash "$root/bootstrap.sh" --dry-run >"$tmp/output" 2>&1 || fail "package preview"
grep -q 'Packages to install: kubectl helm' "$tmp/output" || fail "preview missing packages"
grep -q 'Skipping RUST' "$tmp/output" || fail "ignored development group"
grep -q 'Skipping AZURE_CLI' "$tmp/output" || fail "ignored azure group"
[[ ! -s $tmp/log ]] || fail "preview invoked installation"

rm "$bin/omarchy"
# shellcheck disable=SC2016 # Expanded by the isolated shell.
if env -i HOME="$tmp/home" PATH="$bin" DOTFILES_PROFILE=omarchy LOG="$tmp/log" \
    bash -c 'source "$1"; pacman_install rustup' _ "$root/install/lib/helpers.sh" >"$tmp/output" 2>&1; then
    fail "ignored missing omarchy"
fi
[[ ! -s $tmp/log ]] || fail "attempted direct package installation"
echo "Omarchy installer checks passed."
