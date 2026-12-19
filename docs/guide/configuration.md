# Configuration

Customize bootstrap with environment variables, skip flags, local shell files, and local Git overrides.

## Environment variables

| Variable | Effect |
|----------|--------|
| `ONLY_STOW=1` | Skip package and runtime installers. Stow and post-stow config steps still run (also accepted on Windows as an alias for `ONLY_LINK=1`) |
| `ONLY_LINK=1` | Windows only: skip package and runtime installers, then link dotfiles and run `install/git-config.ps1` |
| `SKIP_<STEP>=1` | Skip a specific bootstrap step (see [SKIP flags](#skip-flags)) |
| `APPLY_MACOS_DEFAULTS=1` | Opt in to macOS system preferences in `install/macos-defaults.sh` |
| `DISABLE_MACOS_QUARANTINE=1` | With `APPLY_MACOS_DEFAULTS=1`, disable macOS download quarantine dialogs (`LSQuarantine`) |
| `EXTRA_TOOLS="pkg1 pkg2"` | Additional apt or pacman packages to install alongside defaults |
| `EXTRA_CONFLICT_FILES="path1"` | Extra `$HOME`-relative files to back up before stowing |
| `BREWFILE_PATH=/path` | Override the macOS Brewfile path |
| `SKIP_MACOS_GUI_APPS=1` | Skip macOS GUI app casks (`ghostty`, `visual-studio-code@insiders`, `zed`) |
| `BREW_CLEANUP=1` | Remove Homebrew packages not listed in the Brewfile |
| `BREW_UPDATE=1` | Force `brew update` even when the 24-hour cache stamp is fresh (`BREW_SKIP_UPDATE=1` skips it; `BREW_UPDATE_MAX_AGE_SECONDS` sets the interval) |
| `UPGRADE_PACKAGES=1` | Upgrade already-installed apt, Homebrew, and winget packages (pinned release tools always upgrade to their pin) |
| `GIT_FROM_PPA=1` | Ubuntu only: install Git from the git-core PPA instead of the distro package |
| `UPDATE_ZSH_DEPS=1` | Refresh pinned standalone Zsh plugin and Powerlevel10k checkouts (`ZSH_DATA_DIR` overrides `~/.local/share/zsh`) |
| `DOTFILES_PROFILE=default\|omarchy` | Force the default profile or the [Omarchy profile](./platforms.md#omarchy) (auto-detected by default) |
| `OMARCHY_GROUPS="terminal development kubernetes ai azure"` | Select optional Omarchy package groups. All five are enabled by default. Use `""` for core packages only |
| `OMARCHY_BLESH=1` | Omarchy: install `ble.sh` 0.4 (`blesh-git`) from the AUR for Bash autosuggestions and syntax highlighting |
| `OMARCHY_DEV_ENVS="go bun"` | Omarchy development runtimes. Existing global `mise` pins are respected. Use `""` for none |
| `OMARCHY_AI_CLIS="claude codex copilot"` | Omarchy: AI coding CLIs installed with `omarchy install ai cli` (`""` for none) |
| `DOTFILES_STARSHIP=0` | Omarchy: keep Omarchy's default Starship prompt instead of `~/.config/starship/dotfiles.toml` |
| `DOTFILES_BLESH=0` | Omarchy: disable loading `ble.sh` at Bash startup even when `blesh-git` is installed |
| `AUTO_INSTALL_STOW=0` | Disable automatic `stow` installation when `stow` is missing during the stow step |
| `DOTFILES_MISE_MODE=shims\|activate` | Default `shims` (0 ms shell startup). Set `activate` for full `mise activate` with per-directory `[env]` hooks |
| `SSH_THEME_ENABLED=0` | Disable temporary OSC 10, 11, and 12 terminal tinting during interactive `ssh` sessions (`SSH_THEME_FOREGROUND`, `SSH_THEME_BACKGROUND`, and `SSH_THEME_CURSOR` override `#RRGGBB` colors; skipped automatically inside tmux and non-TTY sessions) |

::: tip Stow-only mode
Run `ONLY_STOW=1 ./bootstrap.sh` (or `just restow`) to relink configs and repair managed hooks. This requires Python 3.8+ and GNU Stow. Set `AUTO_INSTALL_STOW=0` to prevent automatic Stow installation. Preview changes first with `./bootstrap.sh --dry-run`.
:::

## SKIP flags

Set `SKIP_<STEP>=1` to disable individual bootstrap steps.

### Linux and macOS

| Flag | Skips |
|------|-------|
| `SKIP_MACOS` | macOS Homebrew bundle |
| `SKIP_PACKAGES` | Base apt or pacman packages |
| `SKIP_GIT_PPA` | Opt-in git-core PPA step |
| `SKIP_GH` | GitHub CLI from the apt repository (default profile) or Omarchy's curated installer (checked inside `install/omarchy.sh` when `development` is enabled) |
| `SKIP_SSH` | SSH server setup |
| `SKIP_OHMYZSH` | Standalone Zsh plugins and Powerlevel10k |
| `SKIP_FONTS` | MesloLGS NF font installation |
| `SKIP_MISE` | `mise`, pinned Node.js and Go runtimes, and global npm CLIs |
| `SKIP_BUN` | Bun runtime |
| `SKIP_RELEASE_TOOLS` | All pinned release tools (`just`, `lazygit`, `fzf`, `zoxide`, `delta`, `bat`, `fd`, `hyperfine`, `glow`, `fastfetch`, `atuin`, `yazi`, `superfile`) |
| `SKIP_<TOOL>` | One release tool, such as `SKIP_LAZYGIT` or `SKIP_FZF` |
| `SKIP_TMUX` | Pinned tmux source build |
| `SKIP_NEOVIM` | Neovim AppImage |
| `SKIP_EZA` | `eza` |
| `SKIP_UV` | `uv` |
| `SKIP_AZURE_CLI` | Azure CLI |
| `SKIP_AI_TOOLS` | Herdr, Codex CLI, Claude Code, GitHub Copilot CLI, and Pi |
| `SKIP_RUST` | Rust toolchain through `rustup` |
| `SKIP_WSL` | WSL-specific setup |
| `SKIP_MACOS_DEFAULTS` | macOS system preferences (also requires `APPLY_MACOS_DEFAULTS=1`) |
| `SKIP_STOW` | Symlink step |
| `SKIP_GIT_CONFIG` | All local Git configuration in `install/git-config.sh` |
| `SKIP_GIT_SIGNING` | 1Password SSH commit signing |
| `SKIP_GIT_CREDENTIALS` | GitHub CLI credential helper |
| `SKIP_SHELL` | Default login shell change |
| `SKIP_OMARCHY` | Omarchy profile: extra packages, runtimes, npm globals, AI CLIs, and optional `ble.sh` |
| `SKIP_OMARCHY_CONFIG` | Omarchy profile: hooking `personal.sh` and `dotfiles.gitconfig` into Omarchy's files |

### Windows

| Flag | Skips |
|------|-------|
| `SKIP_PACKAGES` | `winget` base package installs |
| `SKIP_GIT_TOOLS` | Git and shell workflow tools (`zoxide`, `lazygit`, `uv`, `starship`, `eza`, `delta`) |
| `SKIP_NVM` | `nvm-windows` |
| `SKIP_AI_TOOLS` | Herdr, Codex CLI, Claude Code, GitHub Copilot CLI, and Pi Coding Agent |
| `SKIP_RUST` | Rust toolchain |
| `SKIP_FONTS` | MesloLGS NF font installation |
| `SKIP_EXTRAS` | Optional extra CLI tools |
| `SKIP_PROFILE` | PowerShell module setup (`Terminal-Icons`, `PSFzf`) |
| `SKIP_LINK` or `SKIP_STOW` | Dotfile symlinks, junctions, and managed copies |
| `SKIP_GIT_CONFIG` | All local Git configuration (`install/git-config.ps1`) |
| `SKIP_GIT_SSH` | Windows OpenSSH `core.sshCommand` configuration |
| `SKIP_GIT_SIGNING` | 1Password SSH commit signing |
| `SKIP_GIT_CREDENTIALS` | GitHub CLI credential helper |

::: warning
Skipping `STOW` or `LINK` prevents config files from being updated. Skip it only when you manage symlinks manually.
:::

## Windows profile options

Set these variables before starting `pwsh`. The profile loads `local.ps1` last, after it chooses the startup mode.

| Variable | Effect |
|----------|--------|
| `DOTFILES_POWERSHELL_FULL=1` | Load tool hooks and shortcuts in scripts and redirected sessions. By default these sessions load environment settings and local overrides only. |
| `DOTFILES_TERMINAL_ICONS=1` | Load Terminal-Icons for PowerShell listings in interactive sessions. The `eza` shortcuts include icons independently. |
| `DOTFILES_STARSHIP_FAST=1` | Omit Git file status from the prompt. Keep the branch and other modules. An explicit `STARSHIP_CONFIG` takes precedence. |

For example, to try the faster prompt in a new shell:

```powershell
$env:DOTFILES_STARSHIP_FAST = '1'
pwsh
```

In interactive shells, `gc`, `gcm`, `gl`, and `gp` invoke the [Git shortcuts](../reference/aliases.md#git-shortcuts). Use `Get-Content`, `Get-Command`, `Get-Location`, and `Get-ItemProperty` for the original PowerShell commands.

## Local shell overrides

Put machine-specific, untracked exports, aliases, or environment variables in:

- **Linux, macOS, and Omarchy**: `~/.config/shell/local.sh` (sourced last by `common.sh` and `personal.sh`)
- **Windows (PowerShell)**: `~/.config/powershell/local.ps1` (sourced last by `Microsoft.PowerShell_profile.ps1`)

## Shared agent instructions

Bootstrap links shared writing instructions (`ai/.agents/instructions.md`) for Codex, Claude Code, GitHub Copilot CLI, Antigravity, and OpenCode on all supported platforms. Agents apply `unslop` to all prose and `technical-writing` to documentation, pull request descriptions, and commit messages.

- The default Unix profile stows the `ai` package.
- Omarchy links the same file through the `omarchy/` overlay. Keep Omarchy local instructions in `~/.agents/AGENTS.md`. The shared instructions tell agents to read that file at the start of each session, and bootstrap backs up and restores existing links to it on uninstall. You can edit `~/.agents/AGENTS.md` without rerunning bootstrap.
- Windows links each agent to `ai/.agents/instructions.md` and falls back to managed copies when symlinks are blocked. Rerun `bootstrap.ps1` after editing the instructions to refresh managed copies.

Install both skills separately in each environment where you run agents (requires `npx`):

```bash
npx skills add cursor/plugins -g --skill unslop technical-writing
```

Update both skills with:

```bash
npx skills update -g unslop technical-writing
```

Start a new session after updating skills. You do not need to rerun bootstrap. In Copilot CLI, run `/instructions` to verify that it loaded `~/.copilot/copilot-instructions.md`. The repository's `.github/copilot-instructions.md` still applies to this repository.

T3 Code stores Antigravity profiles separately under `~/.t3/userdata/providers/antigravity/`. For each profile you use, symlink its `config/AGENTS.md` to `~/.agents/instructions.md` once.

## Global npm CLIs

Global npm packages are installed as [mise npm tools](https://mise.jdx.dev/dev-tools/backends/npm.html), each in its own directory, so they survive Node.js upgrades and reinstall automatically on every machine. Do not run `npm install -g`.

- AI coding CLIs (Codex, Claude Code, Copilot, and Pi) are declared in `install/ai-tools.sh`.
- Other global CLIs live in `install/npm-globals.txt`, one package per line. Append `allow-builds` when a package needs its own install scripts, which `mise` skips by default.
- When migrating from `nvm`, run `scripts/import-npm-globals.sh` once per machine to copy existing global packages into `install/npm-globals.txt`, review the list, and commit it.

## Git identity

Identity, signing key, and `delta` settings live in one shared file, `~/.config/git/dotfiles.gitconfig`. The default profile's `~/.gitconfig` includes it and adds editor, ignore file, color, and alias settings. The shared file includes `~/.gitconfig.local` for machine-specific overrides and `~/.gitconfig.accounts` last for multi-account `includeIf` routing. Both override files are untracked.

```ini
# ~/.gitconfig.local (machine-specific defaults)
[user]
    name = Your Name
    email = you@example.com
```

```ini
# ~/.gitconfig.accounts (per-directory and per-remote account overrides)
[includeIf "gitdir/i:~/Source/github.com/<username>/"]
    path = ~/.gitconfig-<username>
```

### Automatic Git configuration

Bootstrap (`install/git-config.sh` on Unix, `install/git-config.ps1` on Windows) configures these settings in `~/.gitconfig.local` when the required binaries are present:

| Feature | Condition | Disable with |
|---------|-----------|--------------|
| **Windows OpenSSH for Git** | Windows `OpenSSH\ssh.exe` detected | `SKIP_GIT_SSH=1` |
| **1Password SSH signing** | `op-ssh-sign` binary detected | `SKIP_GIT_SIGNING=1` |
| **GitHub credential helper** | `gh` CLI detected | `SKIP_GIT_CREDENTIALS=1` |

- **Windows OpenSSH for Git** sets `core.sshCommand` to Windows OpenSSH so Git can use the 1Password Windows SSH agent pipe.
- **1Password SSH signing** sets `gpg.format=ssh`, `gpg.ssh.program`, and `commit.gpgsign=true`.
- **GitHub credential helper** sets `gh auth git-credential` for GitHub, Gist, and any other `gh`-authenticated hosts.

## Adding new config modules

To add a new tool's configuration to the default profile:

1. Create a directory that mirrors `$HOME`:

   ```bash
   mkdir -p alacritty/.config/alacritty
   cp ~/.config/alacritty/alacritty.toml alacritty/.config/alacritty/alacritty.toml
   ```

2. Add `"alacritty"` to `STOW_DIRS` and its target paths to `CONFLICT_FILES` in `bootstrap.sh`.

3. Restow to create the symlinks:

   ```bash
   stow -v -R -t "$HOME" -d "$(pwd)" alacritty
   ```

::: tip
GNU Stow maps the directory layout inside each package into `$HOME`. A file at `alacritty/.config/alacritty/alacritty.toml` becomes a symlink at `~/.config/alacritty/alacritty.toml`.
:::
