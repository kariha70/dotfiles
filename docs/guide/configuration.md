# Configuration

Customize the bootstrap behavior with environment variables, skip flags, and local Git overrides.

## Environment Variables

| Variable | Effect |
|----------|--------|
| `ONLY_STOW=1` | Skip package and runtime installers. Stow and post-stow configuration still run |
| `SKIP_<STEP>=1` | Skip a specific step (see [full list below](#skip-flags)) |
| `APPLY_MACOS_DEFAULTS=1` | Opt-in to macOS system preferences automation |
| `DISABLE_MACOS_QUARANTINE=1` | Opt-in (with `APPLY_MACOS_DEFAULTS=1`): disable macOS download quarantine dialogs (`LSQuarantine`) |
| `EXTRA_TOOLS="pkg1 pkg2"` | Additional apt or pacman packages to install alongside defaults |
| `EXTRA_CONFLICT_FILES="path1"` | Extra files to back up before stowing |
| `BREWFILE_PATH=/path` | Override the macOS Brewfile location |
| `SKIP_MACOS_GUI_APPS=1` | Skip macOS GUI app casks (`ghostty`, `visual-studio-code@insiders`, `zed`) |
| `BREW_CLEANUP=1` | Remove unlisted Homebrew packages after install |
| `UPGRADE_PACKAGES=1` | Also upgrade already-installed apt, Homebrew, and winget packages (pinned tools always upgrade to their pin) |
| `GIT_FROM_PPA=1` | Ubuntu only: install Git from the git-core PPA instead of the distro package |
| `DOTFILES_PROFILE=default\|omarchy` | Force the full profile or the [Omarchy profile](./platforms.md#omarchy) (auto-detected by default) |
| `OMARCHY_GROUPS="terminal development kubernetes ai azure"` | Select optional groups. All five are enabled by default. Use `""` for the core only |
| `OMARCHY_BLESH=1` | Omarchy: install ble.sh 0.4 (`blesh-git`) from the AUR for bash autosuggestions and syntax highlighting |
| `OMARCHY_DEV_ENVS="go bun"` | Omarchy development runtimes. Existing global mise versions are respected. Use `""` for none |
| `OMARCHY_AI_CLIS="claude codex copilot"` | Omarchy: AI coding CLIs installed with `omarchy install ai cli` (`""` for none) |
| `AUTO_INSTALL_STOW=0` | Disable automatic `stow` installation when `stow` is missing during the stow step |
| `DOTFILES_MISE_MODE=shims\|activate` | Default `shims` (0 ms shell startup); set `activate` for full `mise activate` with automatic per-directory `[env]` hooks |
| `SSH_THEME_ENABLED=0` | Disable temporary OSC 10/11/12 terminal tinting during interactive `ssh` sessions (`SSH_THEME_FOREGROUND`, `SSH_THEME_BACKGROUND`, `SSH_THEME_CURSOR` override `#RRGGBB` colors; automatically skipped in tmux and non-TTY sessions) |

::: tip Stow-only mode
Run `ONLY_STOW=1 ./bootstrap.sh` to re-link configs and repair hooks. This requires Python 3.8+ and GNU Stow. Set `AUTO_INSTALL_STOW=0` to prevent automatic Stow installation. Preview with `./bootstrap.sh --dry-run`.
:::

## SKIP Flags

Use `SKIP_<STEP>=1` to disable individual bootstrap steps.

### Linux / macOS

| Flag | Skips |
|------|-------|
| `SKIP_MACOS` | macOS Homebrew bundle |
| `SKIP_PACKAGES` | Base apt or pacman packages |
| `SKIP_GIT_PPA` | Opt-in git-core PPA step |
| `SKIP_GH` | GitHub CLI from the apt repository or Omarchy’s curated installer |
| `SKIP_SSH` | SSH server setup |
| `SKIP_OHMYZSH` | Standalone Zsh plugins + Powerlevel10k |
| `SKIP_FONTS` | MesloLGS Nerd Font installation |
| `SKIP_MISE` | mise with the pinned Node.js and Go runtimes and global npm CLIs |
| `SKIP_BUN` | Bun runtime |
| `SKIP_RELEASE_TOOLS` | All pinned release tools (just, lazygit, fzf, zoxide, delta, bat, fd, hyperfine, glow, fastfetch, atuin, yazi, superfile) |
| `SKIP_<TOOL>` | One release tool, e.g. `SKIP_LAZYGIT` or `SKIP_FZF` |
| `SKIP_TMUX` | Pinned tmux source build |
| `SKIP_NEOVIM` | Neovim AppImage |
| `SKIP_EZA` | eza (modern `ls`) |
| `SKIP_UV` | uv (Python package manager) |
| `SKIP_AZURE_CLI` | Azure CLI |
| `SKIP_AI_TOOLS` | Herdr, Codex, Claude Code, GitHub Copilot CLI, and Pi |
| `SKIP_RUST` | Rust toolchain via rustup |
| `SKIP_WSL` | WSL-specific setup |
| `SKIP_MACOS_DEFAULTS` | macOS system preferences (also requires `APPLY_MACOS_DEFAULTS=1` to run) |
| `SKIP_STOW` | Symlink step |
| `SKIP_GIT_CONFIG` | All local Git configuration below |
| `SKIP_GIT_SIGNING` | 1Password SSH commit signing |
| `SKIP_GIT_CREDENTIALS` | GitHub credential helper |
| `SKIP_SHELL` | Default shell change |
| `SKIP_OMARCHY` | Omarchy profile: extra packages, dev envs, npm globals, ble.sh |
| `SKIP_OMARCHY_CONFIG` | Omarchy profile: hooking `personal.sh` and `dotfiles.gitconfig` into Omarchy's files |

### Windows

| Flag | Skips |
|------|-------|
| `SKIP_PACKAGES` | winget package installs |
| `SKIP_GIT_TOOLS` | Git-related tool setup |
| `SKIP_NVM` | nvm-windows |
| `SKIP_AI_TOOLS` | Herdr, Codex, Claude Code, and GitHub Copilot CLI |
| `SKIP_RUST` | Rust toolchain |
| `SKIP_FONTS` | Font installation |
| `SKIP_EXTRAS` | Extra tools |
| `SKIP_PROFILE` | PowerShell profile linking |
| `SKIP_LINK` (or `SKIP_STOW`) | Dotfile symlinks/junctions |
| `SKIP_GIT_CONFIG` | All local Git configuration (`install/git-config.ps1`) |
| `SKIP_GIT_SSH` | Windows OpenSSH `core.sshCommand` configuration |
| `SKIP_GIT_SIGNING` | 1Password SSH commit signing |
| `SKIP_GIT_CREDENTIALS` | GitHub credential helper |

::: warning
Skipping `STOW` / `LINK` means your config files won't be updated. Only skip this if you manage symlinks manually.
:::

## Local Shell Overrides

Place machine-specific, untracked exports, aliases, or tokens in:

- **Linux / macOS / Omarchy**: `~/.config/shell/local.sh` (sourced last by both `common.sh` and `personal.sh`)
- **Windows (PowerShell)**: `~/.config/powershell/local.ps1` (sourced last by `Microsoft.PowerShell_profile.ps1`)

## Global npm CLIs

Global npm packages are installed as [mise npm tools](https://mise.jdx.dev/dev-tools/backends/npm.html),
each in its own directory, so they survive Node.js version changes and are
reinstalled automatically on every machine. Do not use `npm install -g`.

- **AI coding CLIs** (Codex, Claude Code, Copilot, Pi) are declared in `install/ai-tools.sh`.
- **Everything else** goes in `install/npm-globals.txt`, one package per line.
  Append `allow-builds` when a package needs its own install scripts, which mise
  skips by default.
- **Migrating from nvm:** run `scripts/import-npm-globals.sh` once per machine to
  copy the existing global packages into the list, review it, and commit.

## Git Identity

Identity, signing key, and delta settings live in one file shared by every profile, `~/.config/git/dotfiles.gitconfig`; the default profile's `~/.gitconfig` includes it and adds its editor, ignore file, and aliases. The shared file includes `~/.gitconfig.local` for machine-specific overrides and `~/.gitconfig.accounts` (last) for multi-account `includeIf` routing. Both files are untracked.

```ini
# ~/.gitconfig.local — machine-specific defaults
[user]
    name = Your Name
    email = you@example.com
```

```ini
# ~/.gitconfig.accounts — per-directory / per-remote account overrides
[includeIf "gitdir/i:~/Source/github.com/<username>/"]
    path = ~/.gitconfig-<username>
```

### Automatic Git Configuration

Bootstrap (`install/git-config.sh` on Linux/macOS, `install/git-config.ps1` on Windows) auto-configures the following in `~/.gitconfig.local` when the relevant tools are detected:

| Feature | Condition | Disable with |
|---------|-----------|-------------|
| **Windows OpenSSH for Git** | Windows `OpenSSH\ssh.exe` detected | `SKIP_GIT_SSH=1` |
| **1Password SSH signing** | `op-ssh-sign` binary detected | `SKIP_GIT_SIGNING=1` |
| **GitHub credential helper** | `gh` CLI detected | `SKIP_GIT_CREDENTIALS=1` |

- **Windows OpenSSH for Git** — sets `core.sshCommand` to Windows OpenSSH so Git uses the 1Password Windows SSH agent pipe
- **1Password SSH signing** — enables `gpg.format=ssh` for commit signing via 1Password's SSH agent
- **GitHub credential helper** — sets `gh auth` as the HTTPS credential helper for GitHub, Gist, and any additional `gh`-authenticated hosts

## Adding New Config Modules

To add a new tool's configuration to the dotfiles:

1. Create a directory that mirrors the home directory structure:

```bash
mkdir -p alacritty/.config/alacritty
cp ~/.config/alacritty/alacritty.toml alacritty/.config/alacritty/alacritty.toml
```

2. Add the directory name to `STOW_DIRS` in `bootstrap.sh`

3. Restow to activate:

```bash
stow -v -R -t "$HOME" -d "$(pwd)" alacritty
```

::: tip
GNU Stow maps the directory structure inside each package to your home directory. A file at `alacritty/.config/alacritty/alacritty.toml` becomes a symlink at `~/.config/alacritty/alacritty.toml`.
:::
