# Copilot instructions

## Project overview

GNU Stow manages these dotfiles on Ubuntu, Arch Linux, Omarchy, macOS (Homebrew), and WSL. Windows uses PowerShell 7+ and link helpers instead of Stow. Each default top-level package directory (`bash/`, `git/`, `vim/`, `zsh/`, `tmux/`, `nvim/`, `ai/`) mirrors `$HOME` and is symlinked by Stow. On Omarchy, only the `omarchy/` overlay package is stowed.

## Commands

```bash
# Full bootstrap (Linux and macOS)
./bootstrap.sh

# Test a single installer
bash install/<script>.sh        # Example: bash install/eza.sh

# Restow after config edits
just restow
# Or directly for the default profile:
stow -v -R -t "$HOME" -d "$(pwd)" bash git vim zsh tmux nvim ai

# Lint all shell scripts and shared shell layers
just lint
# Runs: shellcheck bootstrap.sh install/*.sh install/lib/*.sh scripts/*.sh omarchy/.config/shell/*.sh bash/.config/shell/*.sh

# Run linting, pin checks, tool parity, profile tests, and relocation tests
just test

# Bump pinned versions and checksums
bash scripts/bump-versions.sh  # Regenerates install/versions.env and install/versions.ps1

# Windows bootstrap
pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\bootstrap.ps1
```

CI runs ShellCheck, PSScriptAnalyzer, version-pin validation, tool parity checks, cross-platform bootstrap smoke tests, and `scripts/test-agent-instructions.ps1` on every push and pull request to `main`.

## Architecture

### Stow symlink layout

Default Stow packages (`STOW_DIRS` in `bootstrap.sh`): `bash git vim zsh tmux nvim ai`. Each package's contents map into `$HOME`:

```text
bash/.bashrc                     -> ~/.bashrc
bash/.bash_aliases               -> ~/.bash_aliases
bash/.config/shell/              -> ~/.config/shell/
bash/.config/atuin/config.toml   -> ~/.config/atuin/config.toml
bash/.config/ripgreprc           -> ~/.config/ripgreprc
zsh/.zshrc                       -> ~/.zshrc
git/.gitconfig                   -> ~/.gitconfig
git/.config/git/                 -> ~/.config/git/ (dotfiles.gitconfig, shared with Omarchy)
tmux/.tmux.conf                  -> ~/.tmux.conf
nvim/.config/nvim/               -> ~/.config/nvim/
ai/.agents/instructions.md       -> ~/.agents/instructions.md (plus agent symlinks)
```

### Shared shell logic

Bash and Zsh both source `~/.config/shell/common.sh` at the end of their rc files. `common.sh` configures `PATH`, `fzf`, tool hooks, cached and lazy completions, `aliases-common.sh`, `~/.bash_aliases`, `mise-activate.sh`, `functions.sh`, `ssh-theme.sh`, and optional `~/.config/shell/local.sh`. Shell-specific logic (prompt, Zsh completion, and standalone Zsh plugins) stays in `.bashrc` and `.zshrc`. `functions.sh`, `aliases-common.sh`, and `ssh-theme.sh` are also symlinked into the Omarchy overlay (`omarchy/.config/shell/`).

### Installer orchestration

`bootstrap.sh` runs the installers listed in `INSTALL_STEPS` (or `OMARCHY_INSTALL_STEPS` on Omarchy) in order. `run_step` checks `SKIP_<STEP>` environment variables automatically. Each installer decides whether it applies to the current platform (macOS, Ubuntu, Arch, WSL, or Omarchy) and can be run standalone. After stowing, `CONFIG_STEPS` (`install/git-config.sh` and `install/default-shell.sh`, or `OMARCHY_CONFIG_STEPS` on Omarchy) adjust local configuration and still run when `ONLY_STOW=1`. macOS system defaults (`install/macos-defaults.sh`) require `APPLY_MACOS_DEFAULTS=1`.

### Git config hierarchy

`git/.config/git/dotfiles.gitconfig` (stowed to `~/.config/git/dotfiles.gitconfig`) holds settings shared across all profiles: identity, signing key, and delta. The default profile's `.gitconfig` includes it and adds default-profile settings. The Omarchy overlay links to the same file (`omarchy/.config/git/dotfiles.gitconfig`). The shared file includes `~/.gitconfig.local` (written by `install/git-config.sh` and `install/git-config.ps1` for signing and credentials) and `~/.gitconfig.accounts` (optional multi-account `includeIf` rules). Never put secrets in tracked files.

### Windows flow

`bootstrap.ps1` defines `$installerSteps` and calls `Invoke-InstallerStep` for each step. Dotfile linking uses `New-DotfileLink` and `New-AgentInstructionLink` from `install/lib/helpers.ps1` instead of Stow.

## Key conventions

### Installer script pattern

Every installer in `install/` follows this structure:

```bash
#!/bin/bash
set -e
set -o pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
# shellcheck source=lib/helpers.sh
source "$SCRIPT_DIR/lib/helpers.sh"        # Always hard-source, never conditional
source_versions "$SCRIPT_DIR"              # Loads install/versions.env

if is_macos; then echo "Managed via Homebrew"; exit 0; fi
```

Tools distributed as GitHub release assets do not get dedicated installers unless they need special handling. Add them to `install/lib/releases.sh` and install them with `install_release <tool>` (or list them in `RELEASE_TOOLS` so `install/release-tools.sh` installs them). `install_release` downloads, verifies, extracts, and installs the asset, and skips installation when an existing command already satisfies the pinned version.

### `helpers.sh` functions

| Function | Purpose |
|----------|---------|
| `is_wsl`, `is_macos`, `is_linux`, `is_omarchy` | Platform and profile detection |
| `is_true` | Parse boolean environment variable values |
| `get_arch` | Normalize CPU architecture to `x86_64` or `arm64` |
| `apt_update_once`, `apt_update_force` | Run `apt-get update` once per session or force a refresh |
| `pacman_update_once`, `pacman_install` | Upgrade Arch once per session and install signed packages (`omarchy pkg add` on Omarchy) |
| `package_is_installed`, `apt_package_available`, `pacman_package_available` | Query installed or available distro packages |
| `filter_missing_packages` | Return only packages not yet installed |
| `download_and_verify <url> <output> <sha> <label>` | Download and verify SHA256 (fail-closed) |
| `verify_sha256`, `sha256_file` | Checksum verification primitives |
| `source_versions "$SCRIPT_DIR"` | Load `install/versions.env` |
| `normalize_version`, `version_at_least` | Parse and compare version strings |
| `command_version`, `pinned_version_satisfied` | Read a command's version and compare it with a pin |
| `release_info`, `install_release` | Describe and install a pinned release from `install/lib/releases.sh` |
| `install_verified_deb` | Download, verify, and install a `.deb` package |
| `fetch_apt_key`, `install_apt_source` | Verify an apt signing key fingerprint and add its repository |
| `resolve_mise_bin`, `mise_install_npm_tools` | Locate `mise` and install npm CLIs as mise tools |
| `load_brew_shellenv` | Load Homebrew's environment when `brew` is not on `PATH` |
| `append_unique` | Add an item to an array without duplicates |

### Version pinning

All versions and SHA256 checksums live in `install/versions.env` (Bash) and `install/versions.ps1` (PowerShell). Release assets use uniform names: `<TOOL>_VERSION` (without a leading `v`) and `<TOOL>_SHA256_<arch>` with `x86_64`, `arm64`, or `any`. Git-pinned repositories use the `_REF` suffix with full commit SHAs. Run `bash scripts/bump-versions.sh` to fetch the latest releases and recompute checksums.

### Adding a new installer

1. For a GitHub release asset, add a `release_info` entry in `install/lib/releases.sh` and add the tool to `RELEASE_TOOLS` (or call `install_release` from a dedicated installer). `scripts/bump-versions.sh` and `scripts/check-version-pins.sh` pick it up automatically.
2. Otherwise, create `install/<name>.sh` using the pattern above, add its pins to `scripts/bump-versions.sh`, and add an entry to `INSTALL_STEPS` in `bootstrap.sh`.
3. Run `bash scripts/bump-versions.sh` and `bash scripts/check-version-pins.sh` to update and validate both pin files.

### Adding a new Stow package

1. Create a top-level directory (for example, `alacritty/`) mirroring the `$HOME` layout.
2. Append the package to `STOW_DIRS` and its targets to `CONFLICT_FILES` in `bootstrap.sh`.
3. Preview linking with `stow -v -n -t "$HOME" <package>` or `./bootstrap.sh --dry-run`.

### Style

- Use `set -e`, `set -o pipefail`, and strict quoting in all Bash scripts.
- Use `command -v` for tool existence checks instead of `which`.
- Detect WSL with `is_wsl` instead of inline `/proc/version` checks.
- Name files in lowercase with hyphens.
- Use `feat:`, `fix:`, `chore:`, `perf:`, `refactor:`, or `docs:` commit prefixes with imperative subjects.
- Keep installers idempotent so reruns produce no side effects.
- Require SHA256 verification on every download and fail closed on mismatch.
