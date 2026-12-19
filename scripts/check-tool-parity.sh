#!/bin/bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LINUX_FILES=("$ROOT_DIR"/install/*.sh)
MACOS_FILES=("$ROOT_DIR/install/Brewfile" "$ROOT_DIR/install/ai-tools.sh" "$ROOT_DIR/install/mise.sh")
WINDOWS_FILES=("$ROOT_DIR"/install/*.ps1 "$ROOT_DIR/install/packages.psd1")
# shellcheck source=../install/lib/releases.sh
source "$ROOT_DIR/install/lib/releases.sh"

fail() {
    echo "Tool parity validation failed: $*" >&2
    exit 1
}

contains() {
    local needle="$1"
    shift
    grep -Fq -- "$needle" "$@"
}

# Linux declarations:
#   release:<tool>  pinned release in install/lib/releases.sh
#   package:<pkg>   package listed in install/packages.sh
#   <text>          literal text in an install/*.sh script
linux_declared() {
    case "$1" in
        release:*)
            case " ${PINNED_RELEASES[*]} " in
                *" ${1#release:} "*) return 0 ;;
            esac
            return 1 ;;
        package:*)
            grep -Eq "(^|[[:space:](])${1#package:}([[:space:])]|$)" "$ROOT_DIR/install/packages.sh" ;;
        *)
            contains "$1" "${LINUX_FILES[@]}" ;;
    esac
}

# Omarchy declarations:
#   base            shipped in Omarchy's base image
#   curated:<pkg>  installed via Omarchy’s curated helper
#   pkg:<pkg>       package listed in OMARCHY_PACKAGES (install/omarchy.sh)
#   dev-env:<name>  default runtime in OMARCHY_DEV_ENVS (install/lib/omarchy.sh)
#   ai-cli:<name>   default agent in OMARCHY_AI_CLIS (install/lib/omarchy.sh)
omarchy_declared() {
    local omarchy_sh="$ROOT_DIR/install/omarchy.sh"
    case "$1" in
        base)
            local manifest="${OMARCHY_PATH:-/usr/share/omarchy}/install/omarchy-base.packages" pkg="$2"
            case "$pkg" in node) pkg=nodejs ;; rg) pkg=ripgrep ;; esac
            [[ ! -r $manifest ]] || grep -Fxq -- "$pkg" "$manifest" ;;
        curated:*)
            contains "pacman_install ${1#curated:}" "$omarchy_sh" ;;
        pkg:*)
            grep -Eq "(^|[[:space:](])${1#pkg:}([[:space:])]|$)" \
                < <(sed -n '/^OMARCHY_PACKAGES=(/,/^read -r -a extra_tools/p' "$omarchy_sh") ;;
        dev-env:*)
            grep -Eq "OMARCHY_DEV_ENVS-([^}]*[[:space:]])?${1#dev-env:}([[:space:]}]|$)" "$ROOT_DIR/install/lib/omarchy.sh" ;;
        ai-cli:*)
            grep -Eq "OMARCHY_AI_CLIS-([^}]*[[:space:]])?${1#ai-cli:}([[:space:]}]|$)" "$ROOT_DIR/install/lib/omarchy.sh" ;;
        *)
            return 1 ;;
    esac
}

# command|Linux|Homebrew|Windows|Omarchy
tool_declarations=(
    'age|package:age|brew "age"|FiloSottile.age|pkg:age'
    'atuin|release:atuin|brew "atuin"|Atuinsh.Atuin|pkg:atuin'
    'bat|release:bat|brew "bat"|sharkdp.bat|base'
    'btop|package:btop|brew "btop"|aristocratos.btop4win|base'
    'btm|package:bottom|brew "bottom"|Clement.bottom|pkg:bottom'
    'delta|release:delta|brew "git-delta"|dandavison.delta|pkg:git-delta'
    'direnv|package:direnv|brew "direnv"|direnv.direnv|pkg:direnv'
    'dust|package:dust|brew "dust"|bootandy.dust|pkg:dust'
    'duf|package:duf|brew "duf"|muesli.duf|pkg:duf'
    'eza|EZA_KEY_FINGERPRINT|brew "eza"|eza-community.eza|base'
    'fastfetch|release:fastfetch|brew "fastfetch"|Fastfetch-cli.Fastfetch|base'
    'fd|release:fd|brew "fd"|sharkdp.fd|base'
    'fzf|release:fzf|brew "fzf"|junegunn.fzf|base'
    'gh|GH_APT_KEYRING_SHA256|brew "gh"|GitHub.cli|curated:github-cli'
    'glow|release:glow|brew "glow"|charmbracelet.glow|pkg:glow'
    'go|go@|go@|GoLang.Go|dev-env:go'
    'node|node@|node@|CoreyButler.NVMforWindows|base'
    'gping|package:gping|brew "gping"|orf.gping|pkg:gping'
    'helm|package:helm|brew "helm"|Helm.Helm|pkg:helm'
    'herdr|release:herdr|brew "herdr"|HERDR_WINDOWS_PREVIEW_TAG|pkg:herdr'
    'http|package:httpie|brew "httpie"|HTTPie.HTTPie|pkg:httpie'
    'hyperfine|release:hyperfine|brew "hyperfine"|sharkdp.hyperfine|pkg:hyperfine'
    'jq|package:jq|brew "jq"|jqlang.jq|base'
    'just|release:just|brew "just"|Casey.Just|pkg:just'
    'kubectl|package:kubectl|brew "kubectl"|Kubernetes.kubectl|pkg:kubectl'
    'lazygit|release:lazygit|brew "lazygit"|JesseDuffield.lazygit|base'
    'mlr|package:miller|brew "miller"|Miller.Miller|pkg:miller'
    'nvim|release:neovim|brew "neovim"|Neovim.Neovim|base'
    'procs|package:procs|brew "procs"|dalance.procs|pkg:procs'
    'rg|package:ripgrep|brew "ripgrep"|BurntSushi.ripgrep.MSVC|base'
    'shellcheck|package:shellcheck|brew "shellcheck"|koalaman.shellcheck|pkg:shellcheck'
    'spf|release:superfile|brew "superfile"|yorukot.superfile|pkg:superfile'
    'tldr|package:tealdeer|brew "tealdeer"|dbrgn.tealdeer|base'
    'xh|package:xh|brew "xh"|ducaale.xh|pkg:xh'
    'yazi|release:yazi|brew "yazi"|sxyazi.yazi|pkg:yazi'
    'zoxide|release:zoxide|brew "zoxide"|ajeetdsouza.zoxide|base'
    'codex|@openai/codex|cask "codex"|OpenAI.Codex|ai-cli:codex'
    'claude|@anthropic-ai/claude-code|cask "claude-code"|Anthropic.ClaudeCode|ai-cli:claude'
    'copilot|@github/copilot|@github/copilot|GitHub.Copilot|ai-cli:copilot'
    'pi|@earendil-works/pi-coding-agent|brew "pi-coding-agent"|EarendilWorks.pi|pkg:pi-coding-agent'
)

for declaration in "${tool_declarations[@]}"; do
    IFS='|' read -r command linux_token macos_token windows_token omarchy_token <<< "$declaration"
    linux_declared "$linux_token" || fail "$command is missing from Linux packages"
    contains "$macos_token" "${MACOS_FILES[@]}" || fail "$command is missing from macOS packages"
    contains "$windows_token" "${WINDOWS_FILES[@]}" || fail "$command is missing from Windows packages"
    omarchy_declared "$omarchy_token" "$command" || fail "$command is missing from Omarchy packages"
done

echo "Cross-platform CLI declarations are synchronized."
