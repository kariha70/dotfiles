# Contributing

This guide covers repository layout, shell conventions, testing, and how to add installers or Stow packages.

## Project structure

```text
dotfiles/
├── justfile                        # Maintenance recipes (lint, test, restow, bump, doctor)
├── bootstrap.sh                    # Linux and macOS entry point
├── bootstrap.ps1                   # Windows entry point
├── ai/                             # Shared writing instructions for coding agents
├── bash/                           # Bash config and shared shell layers (stowed to ~/)
├── zsh/                            # Standalone Zsh config (stowed to ~/)
├── git/                            # Git config and shared dotfiles.gitconfig (stowed to ~/)
├── vim/                            # Vim config (stowed to ~/)
├── nvim/                           # Neovim LazyVim config (stowed to ~/.config/nvim)
├── tmux/                           # tmux config (stowed to ~/)
├── omarchy/                        # Omarchy overlay package (stowed to ~/ on Omarchy)
├── windows/                        # Windows PowerShell profile and Starship config
├── install/                        # Modular installers
│   ├── lib/
│   │   ├── helpers.sh              # Platform detection, SHA256 verification, install_release
│   │   ├── releases.sh             # Pinned GitHub release asset definitions
│   │   ├── omarchy.sh              # Omarchy group, runtime, and AI CLI options
│   │   ├── stow.py                 # Stow planning, backups, profile migration, rollback
│   │   ├── hooks.py                # Managed Bash and Git includes for Omarchy
│   │   └── helpers.ps1             # Loads common, link, download, version, and WinGet helpers
│   ├── packages.psd1               # WinGet package groups, IDs, and optional flags
│   ├── versions.env                # Pinned versions and SHA256 checksums (Bash)
│   ├── versions.ps1                # Pinned versions and SHA256 checksums (PowerShell)
│   ├── Brewfile                    # macOS Homebrew manifest
│   ├── npm-globals.txt             # Global npm CLIs installed through mise
│   ├── packages.sh                 # Core apt and pacman packages
│   ├── ohmyzsh.sh                  # Standalone Zsh plugins and Powerlevel10k
│   ├── fonts.sh                    # MesloLGS NF fonts
│   └── *.sh, *.ps1                 # Tool, runtime, and profile installers
├── scripts/
│   ├── bump-versions.sh            # Refresh versions and checksums
│   ├── bump-versions.ps1           # Sync versions.ps1 from versions.env
│   ├── check-version-pins.sh       # Validate required pins and file parity
│   ├── check-tool-parity.sh        # Validate cross-platform CLI parity
│   ├── check-installed-versions.sh # Confirm installed tools satisfy pinned versions
│   ├── doctor.sh                   # Check the installed Omarchy overlay and collisions
│   ├── omarchy-shell.sh            # Benchmark Omarchy Bash startup
│   ├── arch-smoke-test.sh          # Arch Linux bootstrap and idempotency test
│   └── test-*.sh, test-*.ps1       # Automated profile, installer, relocation, and agent tests
├── .github/
│   ├── workflows/                  # CI: lint, bootstrap, bump-versions, and pages
│   └── copilot-instructions.md
├── AGENTS.md                       # AI assistant and contributor guidelines
└── docs/                           # VitePress documentation site
```

Each top-level package directory (`bash/`, `git/`, `vim/`, `zsh/`, `tmux/`, `nvim/`, `ai/`) mirrors the structure of `$HOME` and is symlinked with [GNU Stow](https://www.gnu.org/software/stow/). Shared shell logic lives in `bash/.config/shell/` and is stowed to `~/.config/shell/`. Both `.bashrc` and `.zshrc` source `common.sh` at the end, and the Omarchy overlay symlinks `functions.sh`, `aliases-common.sh`, and `ssh-theme.sh`.

## Coding style

### Shell scripts

- Start every Bash script with `set -e` and `set -o pipefail`.
- Quote variable expansions.
- Check tool availability with `command -v` instead of `which`.
- Detect platforms with `is_wsl`, `is_macos`, `is_linux`, and `is_omarchy` from `install/lib/helpers.sh`.

### Filenames

- Use lowercase filenames with hyphens, such as `release-tools.sh` and `bump-versions.sh`.

### Installer rules

::: tip Always hard-source helpers.sh
Source `install/lib/helpers.sh` unconditionally at the top of every installer. Never fall back to inline helper definitions.
:::

- Call `source_versions "$SCRIPT_DIR"` to load pinned versions and checksums from `install/versions.env`.
- Use `download_and_verify` (or `install_verified_deb` for `.deb` packages) for every third-party download.
- Add GitHub release tools to `install/lib/releases.sh` (`release_info` and `RELEASE_TOOLS`) instead of writing a new installer script.
- Gate pinned installers with `pinned_version_satisfied` so bumping a pin upgrades existing machines on rerun.
- Keep installers idempotent. Append to arrays instead of overwriting them, and guard `sudo` calls with clear messages.

### Linting and automated checks

Run linting and the automated test suite before committing:

```bash
just lint
just test
```

`just lint` runs ShellCheck across `bootstrap.sh`, `install/*.sh`, `install/lib/*.sh`, `scripts/*.sh`, `omarchy/.config/shell/*.sh`, and `bash/.config/shell/*.sh`.

`just test` runs `just lint` followed by `check-version-pins.sh`, `check-tool-parity.sh`, `test-default-profile.sh`, `test-omarchy-profile.sh`, `test-omarchy-installer.sh`, `test-omarchy-lifecycle.sh`, and `test-stow-relocation.sh`.

Run the Windows checks in PowerShell 7 with Pester 5.7.1. CI also runs PSScriptAnalyzer.

```powershell
Import-Module Pester -RequiredVersion 5.7.1
Invoke-Pester -Path ./scripts
./scripts/test-agent-instructions.ps1
```

Run `pwsh -NoProfile -File ./scripts/benchmark-windows.ps1` in a terminal to measure the profile, first prompt, and module imports in fresh shells. Redirected runs skip the interactive prompt. Add `-IncludeBootstrap` to run the actual installer twice and time both passes. These passes apply changes to your machine and respect the usual skip flags.

The profile tests run in disposable home directories. The Omarchy tests exercise migration, rollback, package selection, and shell hooks. On an Omarchy host, they also load the installed Bash defaults to detect name collisions. Keep the file and directory lists in `bootstrap.sh` updated whenever you add Stow targets so migration and rollback track them.

## Commit conventions

Write small, focused commits with imperative subjects and a category prefix:

| Prefix | Use for |
|--------|---------|
| `feat:` | New features or tools |
| `fix:` | Bug fixes |
| `chore:` | Maintenance and version bumps |
| `docs:` | Documentation changes |
| `refactor:` | Code restructuring without behavior changes |
| `perf:` | Performance improvements |

Examples:

```text
feat: add ARM64 support for tool installers
fix: correct stow target for nvim config
chore: bump lazygit to v0.42.0
docs: update contributing helper reference
refactor: extract download logic into helpers.sh
```

Include a scope when it adds clarity, such as `feat(macos): add Dock autohide default`. Pull request descriptions should state what changed, how you verified it, and any user-facing impact.

## Testing changes

In addition to `just test`, verify installer changes directly on a target machine:

1. Run the modified installer directly:

   ```bash
   bash install/eza.sh
   ```

2. Run the same installer a second time to verify idempotency and confirm it produces no new backups or errors:

   ```bash
   bash install/eza.sh
   ```

3. Check the resulting symlinks in `$HOME` and confirm no unintended `.bak` backups appear:

   ```bash
   ls -l ~/.zshrc ~/.gitconfig ~/.vimrc
   ```

4. Run a full `./bootstrap.sh` when possible.

::: tip Risky edits
Test changes to fonts, SSH, or login shell logic in a disposable VM or container first. Document manual verification steps in your pull request.
:::

## Installer pattern

Start every installer in `install/` with this template:

```bash
#!/bin/bash
set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"
source_versions "$SCRIPT_DIR"
```

Use the helpers from `install/lib/helpers.sh` for platform checks, architecture normalization, and verified downloads:

```bash
if is_wsl; then
	echo "Skipping fonts on WSL."
	exit 0
fi

ARCH="$(get_arch)"
download_and_verify "$URL" "$OUTPUT_FILE" "$EXPECTED_SHA" "tool-name"
```

## Helper functions

`install/lib/helpers.sh` provides these functions:

| Function | Description |
|----------|-------------|
| `is_wsl` | Returns 0 on Windows Subsystem for Linux |
| `is_macos` | Returns 0 on macOS |
| `is_linux` | Returns 0 on Linux, including WSL |
| `is_omarchy` | Returns 0 when the Omarchy profile applies |
| `is_true` | Parses boolean environment variable values (`1`, `true`, `yes`, `y`, `on`) |
| `get_arch` | Normalizes CPU architecture to `x86_64` or `arm64` |
| `apt_update_once`, `apt_update_force` | Runs `sudo apt-get update` once per session, or forces a refresh |
| `pacman_update_once`, `pacman_install` | Performs one Arch Linux system upgrade per session and installs signed packages (delegates to `omarchy pkg add` on Omarchy) |
| `package_is_installed`, `filter_missing_packages` | Checks installed apt or pacman packages and prints missing ones |
| `apt_package_available`, `pacman_package_available` | Checks whether a package exists in apt or pacman repositories |
| `source_versions` | Sources `install/versions.env` relative to the script directory |
| `sha256_file`, `verify_sha256`, `download_and_verify` | Computes and checks SHA256 digests and fails closed on missing or mismatched pins |
| `command_version`, `pinned_version_satisfied` | Reads an installed binary version and compares it against a pinned version |
| `release_info`, `install_release` | Reads asset metadata from `install/lib/releases.sh` and installs a pinned release |
| `install_verified_deb` | Downloads, verifies, and installs an upstream `.deb` package |
| `fetch_apt_key`, `install_apt_source` | Verifies an apt GPG key fingerprint and writes its keyring and source entry |
| `resolve_mise_bin`, `mise_install_npm_tools` | Finds `mise` and installs npm CLIs as mise tools |
| `load_brew_shellenv` | Loads Homebrew onto `PATH` when `brew` is installed outside the current `PATH` |
| `append_unique` | Appends a value to an array only if it is not already present |

::: tip Checksums are mandatory
Every third-party download must have a SHA256 checksum pinned in `install/versions.env`. Use `download_and_verify`, which fails closed when a checksum is missing or does not match. When updating versions, run `bash scripts/bump-versions.sh` or compute `sha256sum` on the downloaded asset before updating the pin.
:::

## AI assistants

This repository includes instruction files for AI coding tools:

- [AGENTS.md](https://github.com/kariha70/dotfiles/blob/main/AGENTS.md) holds repository conventions, coding style, and testing rules.
- [.github/copilot-instructions.md](https://github.com/kariha70/dotfiles/blob/main/.github/copilot-instructions.md) provides GitHub Copilot repository context.
