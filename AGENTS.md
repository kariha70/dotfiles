# Repository guidelines

## Project structure and module organization
- Core configs live in `bash/`, `git/`, `vim/`, `zsh/`, `tmux/`, `nvim/`, and `ai/`. Each directory mirrors files symlinked into `$HOME`.
- Omarchy (`omarchy.org`) gets its own profile, auto-detected by `is_omarchy` (override with `DOTFILES_PROFILE=default` or `DOTFILES_PROFILE=omarchy`). It keeps Bash, Omarchy's `~/.bashrc`, `~/.config/git/config`, Neovim, tmux, fonts, and mise runtimes untouched. Bootstrap runs only `OMARCHY_INSTALL_STEPS` (`install/omarchy.sh`, `install/rust.sh`, `install/azure-cli.sh`), stows only the `omarchy/` overlay package into real `~/.config/{git,shell,starship,atuin}` and agent directories, and `install/omarchy-config.sh` hooks the overlays in with one include each. Never stow files that replace Omarchy-owned configs, never alias names Omarchy defines (`c`, `t`, `n`, `ff`, `ga`, `gd`, `ls`, `cd`), install Arch and OPR packages with `pacman_install` (which delegates to `omarchy pkg add` on Omarchy), and install on-demand AI CLIs with `omarchy install ai cli`.
- `install/` holds modular installers (`packages.sh`, `ohmyzsh.sh`, `fonts.sh`, and others) invoked by the bootstrap flow. Every installer must be safe to rerun. Linux package paths must support both apt-based Ubuntu and pacman-based Arch Linux.
- Shared shell helpers live in `install/lib/helpers.sh`. Always hard-source it (`source "$SCRIPT_DIR/lib/helpers.sh"`) at the top of every installer, and never conditionally fall back to inline definitions. It provides `is_wsl`, `is_macos`, `is_linux`, `is_omarchy`, `is_true`, `apt_update_once`, `apt_update_force`, `pacman_update_once`, `pacman_install`, `package_is_installed`, `apt_package_available`, `pacman_package_available`, `filter_missing_packages`, `get_arch`, `sha256_file`, `verify_sha256`, `source_versions`, `download_and_verify`, `command_version`, `pinned_version_satisfied`, `install_verified_deb`, `fetch_apt_key`, `install_apt_source`, `resolve_mise_bin`, `mise_install_npm_tools`, `release_info`, `install_release`, `load_brew_shellenv`, and `append_unique`.
- Pinned versions and checksums live in `install/versions.env`. Use `source_versions "$SCRIPT_DIR"` instead of inline sourcing. For downloads, use `download_and_verify <url> <output> <sha> <label>` or `install_verified_deb` for `.deb` assets.
- GitHub release assets are described once in `install/lib/releases.sh` (`release_info`). Installers, `scripts/bump-versions.sh`, and pin checks all read it. Add new release tools there and to `RELEASE_TOOLS` instead of writing a new installer. `install_release <tool>` handles download, verification, extraction, and installation. Release pins are named `<TOOL>_VERSION` (no leading `v`) and `<TOOL>_SHA256_{x86_64,arm64}` (or `TMUX_SHA256_any`).
- Pinned installers must not stop at "already installed". Gate them with `pinned_version_satisfied <pin> <command-or-path>...` so bumping a pin upgrades existing machines. Do not install a pinned tool from apt before its pinned installer runs. Arch keeps using pacman.
- Shared shell logic lives in `bash/.config/shell/` and is stowed to `~/.config/shell/`. `common.sh` is the default profile's interactive layer (PATH, fzf, tool hooks, cached and lazy completions, aliases, functions, and optional untracked `~/.config/shell/local.sh`), sourced at the end of both `.bashrc` and `.zshrc`. Put shared interactive setup there and keep only shell-specific setup (prompt, Zsh completion, and standalone Zsh plugins) in the rc files. `functions.sh`, `aliases-common.sh`, and `ssh-theme.sh` are profile-independent and shared with the Omarchy overlay through symlinks in `omarchy/.config/shell/`. They must work in both Bash and Zsh and must not define names Omarchy owns. Shared `atuin/config.toml` and `ripgreprc` live under `bash/.config/` and are symlinked into `omarchy/.config/` (and linked by `bootstrap.ps1` on Windows).
- `bootstrap.sh` runs the installers in `INSTALL_STEPS` (each checks whether it applies to the current platform), stows configs, and then runs the profile's `CONFIG_STEPS` (`install/git-config.sh` and `install/default-shell.sh`, or `OMARCHY_CONFIG_STEPS` on Omarchy). `CONFIG_STEPS` also run when `ONLY_STOW=1`. macOS system defaults are opt-in with `APPLY_MACOS_DEFAULTS=1`.
- Git settings shared by every profile (identity, signing key, delta, `~/.gitconfig.local`, and `~/.gitconfig.accounts`) live once in `git/.config/git/dotfiles.gitconfig`. The Omarchy overlay reaches it through the symlink `omarchy/.config/git/dotfiles.gitconfig`. `git/.gitconfig` includes it and holds only default-profile settings (editor, ignore file, colors, aliases). Do not add settings to `git/.gitconfig` that Omarchy also needs, and do not add settings to `dotfiles.gitconfig` that override Omarchy defaults.
- To add a new config package, create a directory (such as `alacritty/`), add the dotfiles, append the directory to `STOW_DIRS` and its files to `CONFLICT_FILES` in `bootstrap.sh`, and restow.

## Build, test, and development commands
- Run commands from the repository root.
- Bootstrap a machine with `./bootstrap.sh`.
- Iterate on one tool with `bash install/<script>.sh` (for example, `bash install/eza.sh`) instead of running the full bootstrap.
- Restow after config edits with `just restow` or `stow -v -R -t "$HOME" -d "$(pwd)" bash git vim zsh tmux nvim ai`.
- Lint shell scripts with `just lint` (which runs `shellcheck bootstrap.sh install/*.sh install/lib/*.sh scripts/*.sh omarchy/.config/shell/*.sh bash/.config/shell/*.sh`).
- Run the automated test suite with `just test`. It runs `just lint` plus `scripts/check-version-pins.sh`, `scripts/check-tool-parity.sh`, `scripts/test-default-profile.sh`, `scripts/test-omarchy-profile.sh`, `scripts/test-omarchy-installer.sh`, `scripts/test-omarchy-lifecycle.sh`, and `scripts/test-stow-relocation.sh` in disposable home directories (requires `stow`). Run `just test` after touching `bash/`, `zsh/`, `omarchy/`, `ai/`, `install/`, or `bootstrap.sh`.
- CI runs automatically on pushes and pull requests to `main`. It runs ShellCheck, PSScriptAnalyzer, version-pin validation, tool parity checks, cross-platform bootstrap smoke tests (Ubuntu 24.04 and 26.04, Arch Linux, macOS, and Windows), and `scripts/test-agent-instructions.ps1`.

## Coding style and naming conventions
- Write Bash scripts with `set -e` and `set -o pipefail`. Quote variable expansions, use `command -v` checks, and gate OS-specific logic with `is_wsl`, `is_macos`, `is_linux`, and `is_omarchy`.
- Keep installers idempotent. Append to arrays instead of overwriting them, and guard `sudo` calls with clear messages.
- Use lowercase filenames with hyphens. Commit subjects use `feat:`, `fix:`, `chore:`, `perf:`, `refactor:`, or `docs:` prefixes in imperative mood.

## Testing guidelines
- Run `just test` locally to execute linting, pin checks, parity checks, profile tests, Omarchy installer and lifecycle tests, and stow relocation tests.
- Run modified installers directly and, when possible, run `./bootstrap.sh` on native Linux, WSL, or macOS.
- Check idempotency by rerunning the modified installer or `./bootstrap.sh` to confirm a clean second pass with no new backups or errors.
- Confirm Stow results by checking symlinks in `$HOME` (for example, `ls -l ~/.zshrc`) and verifying no unintended backups appear.
- Test risky edits (fonts, SSH, login shell) in a disposable VM or container and document manual verification steps in the pull request.

## Commit and pull request guidelines
- Use small, focused commits with imperative subjects (`feat: add ARM64 support for tool installers`), and include a scope when it helps.
- Describe in pull requests what changed, how you verified it (commands and OS), and any user-facing impact (new tools or changed defaults).
- Link related issues when present, and attach terminal snippets only when they clarify behavior.

## Security and configuration tips
- Installers call `sudo apt-get` or `sudo pacman` and modify login shells. Keep secrets and machine-specific paths out of tracked files and prefer environment variables over tokens.
- Respect WSL and host differences: keep font installs skipped on WSL and leave SSH server setup skipped on WSL unless explicitly needed.
- Every installer that downloads a script or prebuilt archive must verify a SHA256 checksum and fail closed if the pin is missing or mismatched. Use `download_and_verify` from `helpers.sh`. Pins include the release-asset pins from `install/lib/releases.sh` (`<TOOL>_SHA256_*`), `HERDR_WINDOWS_BINARY_SHA256_x86_64`, `BUN_INSTALLER_SHA256`, `UV_INSTALLER_SHA256`, `RUSTUP_INSTALLER_SHA256`, `AZURE_CLI_APT_INSTALLER_SHA256`, `GH_APT_KEYRING_SHA256`, `GIT_CORE_PPA_KEY_FINGERPRINT`, `EZA_KEY_FINGERPRINT`, `MESLO_*_TTF_SHA256`, `HOMEBREW_INSTALL_REF`, `HOMEBREW_INSTALLER_SHA256`, and optional `HOMEBREW_INSTALLER_URL`.
- When updating versions, run `bash scripts/bump-versions.sh` or download the matching asset and compute `sha256sum` before setting the pin.
