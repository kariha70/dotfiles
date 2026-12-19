# Platform details

The repository supports Linux (Ubuntu, Arch Linux, and Omarchy), WSL, macOS, and Windows, with platform-specific installers and config layouts.

## Linux

Ubuntu 24.04+ and Arch Linux are supported. Bootstrap uses `apt` on Ubuntu and `pacman` on Arch Linux. Arch packages come from the signed official repositories. On Ubuntu, base tools come from `apt`, fast-moving tools come from SHA256-verified pinned upstream releases (upgraded on rerun when a pin changes), and `gh` comes from GitHub's official apt repository.

- The default profile stows `bash`, `git`, `vim`, `zsh`, `tmux`, `nvim`, and `ai`.
- Sets Zsh as the default login shell.
- Installs and enables the SSH server on native Linux (skipped on WSL).
- Ubuntu direct downloads support `x86_64` and `arm64`.
- Official Arch Linux support targets `x86_64`.

::: tip Architecture support
Every direct-download installer detects the CPU architecture at runtime and fetches the matching binary with no manual flags.
:::

## Omarchy

[Omarchy](https://omarchy.org/) is detected automatically (`/usr/share/omarchy/default/bash/rc`) and uses the Omarchy profile. Omarchy already ships Bash with Starship, `mise`, `zoxide`, `fzf`, `eza`, Neovim (LazyVim), `tmux`, a Nerd Font, Node.js, `uv`, and `herdr` and `pi` integrated with its theme system. The Omarchy profile leaves those intact and layers personal settings on top so `omarchy theme set`, `omarchy refresh`, and `omarchy update` keep working.

Omarchy links the shared agent instructions through its own overlay and keeps agent settings and installed skills outside the repository.

### What runs on Omarchy

| Step | What it does |
|------|--------------|
| `install/omarchy.sh` | Installs extra CLIs with `omarchy pkg add` (`stow`, `git-delta`, `direnv`, `atuin`, `bash-preexec`, `just`, `yazi`, `bottom`, `kubectl`, `helm`, and others), installs GitHub CLI through Omarchy's curated installer when missing, installs Go and Bun through `mise` or `omarchy install dev-env`, installs AI CLIs (`claude`, `codex`, `copilot`) with `omarchy install ai cli`, and installs `install/npm-globals.txt` |
| `install/rust.sh` | Installs `rustup` with `omarchy pkg add` (avoids piping an unverified script) |
| `install/azure-cli.sh` | Installs Azure CLI with `omarchy pkg add` |
| Stow `omarchy/` | Links `~/.config/shell/{personal,blesh,aliases-common,functions,ssh-theme}.sh`, `~/.config/git/dotfiles.gitconfig`, `~/.config/starship/dotfiles.toml`, `~/.config/atuin/config.toml`, `~/.config/ripgreprc`, `~/.config/git/ignore`, and the shared agent instruction files |
| `install/git-config.sh` | Configures 1Password SSH signing in `~/.gitconfig.local` while keeping Omarchy's `gh` credential helper |
| `install/omarchy-config.sh` | Adds one `source` line for `personal.sh` to Omarchy's `~/.bashrc` and one `include` for `dotfiles.gitconfig` to `~/.config/git/config` |

### What is skipped on Omarchy

Bootstrap skips `install/ohmyzsh.sh` (standalone Zsh plugins and Powerlevel10k), MesloLGS NF fonts, changing the login shell to Zsh, the default Stow packages (`bash`, `zsh`, `git`, `tmux`, `nvim`, `vim`, `ai`), pinned `tmux`, `Neovim`, `eza`, and release-tool installers, `uv`, `install/ai-tools.sh`, the pinned Node.js and Go `mise` setup, and `install/ssh.sh` (run `bash install/ssh.sh` manually if you want an SSH server).

### Bash parity on Omarchy

| Default profile (Zsh) | Omarchy profile (Bash) |
|-----------------------|------------------------|
| Powerlevel10k | One-line Starship prompt via `~/.config/starship/dotfiles.toml` (`STARSHIP_CONFIG`), using ANSI colors so Omarchy themes apply. Right prompt requires `ble.sh`. Set `DOTFILES_STARSHIP=0` to keep Omarchy's prompt. |
| Zsh history and `compinit` | Omarchy Bash defaults and `bash-completion` |
| Cached `fzf` init | Omarchy's `fzf` key bindings (`Ctrl+T`, `Alt+C`) with `fd --hidden` as file source |
| `extract` and `web_search` (`functions.sh`) | Same `extract`, `google`, and `ddg` functions shared through `functions.sh` |
| Git aliases | `gs`, `gc`, `gco`, `gb`, `gp`, `gl` plus Omarchy's `g`, `gcm`, `gcam`, `gcad` |
| Atuin (`Ctrl+R`) | Atuin via `bash-preexec` (or `ble.sh` hooks when enabled) |
| `zsh-autosuggestions` and `zsh-syntax-highlighting` | [ble.sh](https://github.com/akinomyoga/ble.sh) 0.4 (`blesh-git`), opt-in from the AUR with `OMARCHY_BLESH=1 ./bootstrap.sh` (`DOTFILES_BLESH=0` disables loading at shell startup) |
| `direnv`, `kubectl`/`helm`/`gh` completions, `y`, `k`, `lg`, `ll`, `la`, `l`, `fp`, `cat` to `bat` | Same, configured in `personal.sh` |

Omarchy's own definitions take precedence. The overlay never redefines `ls`, `lt`, `cd`, `t`, `c`, `n`, `ff`, `ga`, or `gd`.

Set `DOTFILES_PROFILE=default ./bootstrap.sh` to force the full profile, or `DOTFILES_PROFILE=omarchy ./bootstrap.sh` to force the Omarchy profile.

### Package selection

The core requires GNU Stow and `git-delta`. Bootstrap queries the installed package database before installing anything and reports unavailable or conflicting optional packages. It stops if the `omarchy` CLI is missing. Run system upgrades separately with `omarchy update`.

| Group | Installs |
|-------|----------|
| `terminal` | Atuin, `bash-preexec`, `hyperfine`, file managers, and terminal utilities |
| `development` | ShellCheck, `direnv`, `just`, GitHub CLI, `mise` runtimes, npm tools, and Rust |
| `kubernetes` | `kubectl` and `helm` |
| `ai` | `herdr`, `pi-coding-agent`, and the agents selected by `OMARCHY_AI_CLIS` |
| `azure` | Azure CLI |

All five groups are enabled by default. Set `OMARCHY_GROUPS=""` to install only the core. `EXTRA_TOOLS` and `OMARCHY_BLESH=1` apply independently of group selection. Omitting a group leaves already-installed tools in place.

```bash
OMARCHY_GROUPS="terminal development" ./bootstrap.sh --dry-run
OMARCHY_GROUPS="terminal development" ./bootstrap.sh
OMARCHY_GROUPS="terminal development" just doctor
```

The `development` group accepts `go`, `bun`, `node`, `deno`, `python`, `java`, and `dotnet` in `OMARCHY_DEV_ENVS`. If a global `mise` version is configured but missing, bootstrap installs that version. Only unconfigured runtimes use `omarchy install dev-env`. Rust runs in its own step controlled by `SKIP_RUST`. Set `SKIP_GH=1` to skip GitHub CLI installation.

### Profile changes and recovery

Omarchy requires `~/.config` as `XDG_CONFIG_HOME`, and bootstrap rejects any other value before changing files. Python 3.8+ and Git are required for configuration planning. Run `./bootstrap.sh --dry-run` to preview selected steps, packages, backups, and links without installing packages or editing configs.

When switching profiles, bootstrap removes links owned by the other profile in this checkout, preserves unrelated symlinks, and stops on conflicting targets. Existing real files are moved to timestamped sibling backups and indexed in `~/.local/state/dotfiles/backups.json` so bootstrap can restore them when a profile releases a path. Older backups without an index entry stay untouched. If Stow fails, bootstrap restores the previous files and links (package and runtime installs are outside that rollback).

| Command | Purpose |
|---------|---------|
| `just doctor` | Checks required commands, the installed base manifest, symlinks, Git and shell hooks, and collisions with Omarchy's Bash definitions |
| `just restow` | Relinks the overlay and repairs missing or incomplete managed includes after a refresh. Runs local Git configuration unless `SKIP_GIT_CONFIG=1` |
| `just benchmark` | Compares warm Bash startup with and without the overlay in a temporary home. Set `BENCH_RUNS` to change the default of 15 runs |
| `./bootstrap.sh --uninstall-omarchy --dry-run` | Previews managed link removal, hook removal, and backup restoration |
| `just uninstall-omarchy` | Removes the managed overlay and restores recorded backups. Installed packages, local Git settings, and `local.sh` remain untouched |

Symlinked Bash and Git config files are left untouched. If you manage them elsewhere, add the includes manually. Git configuration is validated before editing. The SSH tint calls Omarchy's existing `ssh` function so terminal cleanup and automatic reconnect still work even when `SSH_THEME_ENABLED=0`. Optional `ble.sh` installation lets the package manager resolve replacement conflicts instead of removing existing packages manually.

## WSL

Bootstrap detects WSL through `/proc/version` and adjusts Linux behavior:

- Skips SSH server setup and font installation (install fonts on the Windows host).
- Configures Git in `~/.gitconfig.local` to use Windows Credential Manager when detected.
- Installs `wslu` for Windows integration utilities.
- Installs Azure CLI through the apt-based installer.

::: tip Fonts on WSL
Because WSL renders inside a Windows terminal, install MesloLGS NF on Windows via `bootstrap.ps1` or manually.
:::

## macOS

macOS uses Homebrew and `install/Brewfile` for most tools. If `brew` is missing on Apple Silicon (`arm64`), `install/macos.sh` installs Homebrew from a commit-pinned, SHA256-verified installer script. On Intel Macs, install Homebrew into `/usr/local` before running `./bootstrap.sh` (or pass `HOMEBREW_INSTALLER_URL` and `HOMEBREW_INSTALLER_SHA256`).

- All CLI tools come from Homebrew except GitHub Copilot CLI, which `mise` installs from npm to avoid colliding with the AWS Copilot CLI preinstalled on GitHub Actions runners.
- MesloLGS NF fonts are downloaded into `~/Library/Fonts` and SHA256-verified by `install/fonts.sh`.
- Includes Ghostty, Zed, and VS Code Insiders casks (skip with `SKIP_MACOS_GUI_APPS=1`).
- Shell startup loads Homebrew's `PATH`, `fpath` (`site-functions`), and keg-only `rustup` binaries directly in `bash/.config/shell/homebrew.sh` without spawning `brew shellenv`.
- Opt in to system defaults with:

```bash
APPLY_MACOS_DEFAULTS=1 ./bootstrap.sh
```

### macOS defaults

When `APPLY_MACOS_DEFAULTS=1` is set, `install/macos-defaults.sh` configures:

| Area | Changes |
|------|---------|
| **General UI** | Expanded save and print panels, save to local disk instead of iCloud by default, disable automatic termination of inactive apps, and optional `LSQuarantine` opt-out (`DISABLE_MACOS_QUARANTINE=1`) |
| **Finder** | Show hidden files, filename extensions, status bar, path bar, full POSIX path in title bar, folders first, current-folder search scope, list view, and skip `.DS_Store` on network and USB volumes |
| **Dock** | Autohide with zero delay and shortened animation, 36 px icons with 54 px magnification, scale minimize, hide recent applications |
| **Keyboard** | Fast key repeat (`KeyRepeat=2`, `InitialKeyRepeat=15`), press-and-hold disabled globally, full keyboard access in dialogs, and autocorrect, smart quotes, smart dashes, auto-capitalization, and auto-period disabled |
| **Screenshots** | PNG format with no window shadow, saved to `~/Screenshots` |
| **Safari** | Full URL in smart search field, Develop menu, and Web Inspector (skipped softly without Full Disk Access) |
| **Terminal, Activity Monitor, and TextEdit** | UTF-8 only in Terminal.app, main window with all processes sorted by CPU in Activity Monitor, and plain-text UTF-8 defaults in TextEdit |

::: warning
Some macOS defaults require logging out or restarting to take full effect.
:::

## Windows (PowerShell 7+)

Windows uses `bootstrap.ps1` with `winget` and PowerShell modules.

- Checks installed packages once for all enabled groups in `install/packages.psd1`. Uses `Microsoft.WinGet.Client` when available and falls back to `winget list`. With `UPGRADE_PACKAGES=1`, only selected packages with available updates are upgraded.
- Links dotfiles with symlinks or junctions, falling back to managed copies when link creation is restricted.
- Tracks managed copies with `.dotfiles-managed` sidecar markers so rerunning `bootstrap.ps1` updates them automatically.
- Links each coding agent to `ai/.agents/instructions.md`. Rerun `bootstrap.ps1` after editing that file if Windows used managed copies.
- Sets up Atuin history before the first command and loads PSFzf on the first `Ctrl+T`. Terminal-Icons is opt-in. See [Windows profile options](./configuration.md#windows-profile-options).

::: tip Managed-copy fallback
When links are blocked, bootstrap copies the source and writes a `.dotfiles-managed` marker next to the copy. Reruns update managed directories file by file. Local additions stay in place. If a local edit conflicts with a source change, bootstrap backs up the edited file before copying the new version. When a source file disappears, bootstrap removes the copy only if it still matches the previous source.
:::
