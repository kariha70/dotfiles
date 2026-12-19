# Platform Details

The dotfiles support Linux, macOS, Windows, and WSL — each with platform-specific tooling and behavior.

## Linux

Ubuntu 24.04+ and Arch Linux are supported. Bootstrap uses `apt` on Ubuntu and `pacman` on Arch. Arch-native tools come from the signed official repositories. On Ubuntu, fast-moving tools use pinned upstream releases that are **SHA256-verified** before installation and upgraded on rerun when a pin is bumped; gh comes from GitHub's official apt repository.

- The default profile stows `bash`, `git`, `vim`, `zsh`, `tmux`, `nvim`, and `ai`.
- Sets **Zsh** as the default login shell
- SSH server installed and enabled automatically
- Ubuntu direct downloads support **x86_64** and **arm64**
- Official Arch Linux support targets **x86_64**

::: tip Architecture support
Every direct-download installer detects the CPU architecture at runtime and fetches the correct binary. No manual flags are needed.
:::

## Omarchy

[Omarchy](https://omarchy.org/) is detected automatically (`/usr/share/omarchy`) and gets its own **Omarchy profile**. Omarchy already ships an opinionated, themed setup: bash with starship, mise, zoxide, fzf, eza, Neovim (LazyVim), tmux, a Nerd Font, Node.js, uv, and herdr/pi. The profile keeps all of that and only layers personal settings on top, so `omarchy theme set`, `omarchy refresh`, and `omarchy update` keep working.

Omarchy links the shared agent instructions through its own overlay. It keeps agent settings and installed skills outside the repository.

**What runs**

| Step | What it does |
|------|--------------|
| `install/omarchy.sh` | Extra CLIs with `omarchy pkg add` (stow, delta, direnv, atuin, bash-preexec, just, yazi, bottom, kubectl, helm, …), GitHub CLI through the curated installer when missing, Go and Bun via mise or `omarchy install dev-env`, AI CLIs (`claude`, `codex`, `copilot`) with `omarchy install ai cli`, and `install/npm-globals.txt` |
| `install/rust.sh` | rustup via `omarchy pkg add` (Omarchy's own dev-env pipes an unverified script) |
| `install/azure-cli.sh` | Azure CLI via `omarchy pkg add` |
| stow `omarchy/` | `~/.config/shell/{personal,blesh,aliases-common,functions,ssh-theme}.sh`, `~/.config/git/dotfiles.gitconfig`, `~/.config/starship/dotfiles.toml`, `~/.config/atuin/config.toml`, `~/.config/ripgreprc`, `~/.config/git/ignore` |
| `install/git-config.sh` | 1Password SSH signing in `~/.gitconfig.local` (keeps Omarchy's gh credential helper) |
| `install/omarchy-config.sh` | Sources `personal.sh` at the end of Omarchy's `~/.bashrc` and includes `dotfiles.gitconfig` from `~/.config/git/config` (once each) |

**What is skipped**: Oh My Zsh, Powerlevel10k, MesloLGS font, the zsh login shell, the `bash`/`zsh`/`git`/`tmux`/`nvim`/`vim` stow packages, pinned tmux/Neovim/eza/release-tool installs, uv, the npm-based `install/ai-tools.sh` installer, the pinned Node.js/Go runtimes, and the SSH server (run `bash install/ssh.sh` if you want one).

**Bash instead of zsh**: everything the zsh setup provides is available in bash:

| zsh setup | Omarchy profile (bash) |
|-----------|------------------------|
| Powerlevel10k | starship, one line, with `~/.config/starship/dotfiles.toml` (via `STARSHIP_CONFIG`; ANSI colors, so Omarchy themes apply; right side needs ble.sh; `DOTFILES_STARSHIP=0` keeps Omarchy's prompt) |
| Oh My Zsh history/completion | Omarchy's bash defaults + bash-completion |
| `fzf` plugin | Omarchy's fzf key bindings (`Ctrl+T`, `Alt+C`), `fd --hidden` as source |
| `extract`, `web-search` plugins | `extract`, `google`, `ddg` functions (`functions.sh`, shared with the default profile's bash) |
| `git` plugin aliases | `gs gc gco gb gp gl` + Omarchy's `g gcm gcam gcad` |
| atuin (`Ctrl+R`) | atuin via bash-preexec |
| zsh-autosuggestions, zsh-syntax-highlighting | [ble.sh](https://github.com/akinomyoga/ble.sh) 0.4 (`blesh-git`), opt-in from the AUR: `OMARCHY_BLESH=1 ./bootstrap.sh` |
| direnv, kubectl/gh completions, `y` (yazi), `k`, `lg`, `ll`/`la`/`l`, `fp`, `cat`→bat | Same, in `personal.sh` |

Omarchy's own names win: `ls`/`lt` (eza), `cd` (zoxide), `t` (tmux `Work` session), `c` (opencode), `n` (nvim), `ff`, and the `ga`/`gd` worktree functions are not redefined.

Use `DOTFILES_PROFILE=default ./bootstrap.sh` to force the full cross-platform profile instead, or `DOTFILES_PROFILE=omarchy` to force this one.

### Package selection

The core requires GNU Stow and git-delta. Bootstrap checks the installed package database before installing anything and reports unavailable or conflicting optional packages. It stops if the Omarchy CLI is missing. Run system upgrades separately with `omarchy update`.

| Group | Installs |
|---|---|
| `terminal` | Atuin, bash-preexec, hyperfine, file managers and terminal utilities |
| `development` | ShellCheck, direnv, just, GitHub CLI, mise runtimes, npm tools and Rust |
| `kubernetes` | kubectl and Helm |
| `ai` | Herdr, Pi and the agents selected by `OMARCHY_AI_CLIS` |
| `azure` | Azure CLI |

All five groups are enabled by default. Use `OMARCHY_GROUPS=""` for the core alone. Explicit `EXTRA_TOOLS` and `OMARCHY_BLESH=1` are independent of group selection. Omitting a group leaves installed tools in place.

```bash
OMARCHY_GROUPS="terminal development" ./bootstrap.sh --dry-run
OMARCHY_GROUPS="terminal development" ./bootstrap.sh
OMARCHY_GROUPS="terminal development" just doctor
```

The development group accepts `go`, `bun`, `node`, `deno`, `python`, `java` and `dotnet` in `OMARCHY_DEV_ENVS`. If a global mise version is configured but missing, bootstrap installs that version. Only unconfigured runtimes use Omarchy’s dev-env installer. Rust has a separate verified step controlled by `SKIP_RUST`. Set `SKIP_GH=1` to skip GitHub CLI installation.

### Profile changes and recovery

Omarchy uses `~/.config`. Bootstrap rejects a different `XDG_CONFIG_HOME` before making changes. Python 3.8+ and Git are required for configuration planning. Use `./bootstrap.sh --dry-run` to inspect the selected steps, packages, backups and links. The preview describes runtime checks without running their installers.

When switching profiles, bootstrap removes links owned by the other profile in this checkout. It preserves unrelated symlinks and stops on conflicting targets. Existing files are moved to timestamped sibling backups. The backup index at `~/.local/state/dotfiles/backups.json` lets bootstrap restore them when a profile releases a path. Older backups without an index entry stay untouched. A failed Stow operation restores the previous files and links. Packages and runtime installations are outside that rollback.

| Command | Purpose |
|---|---|
| `just doctor` | Check required commands, the installed base manifest, links, Git and shell hooks, and collisions with Omarchy’s Bash definitions |
| `just restow` | Re-link the overlay and repair missing or incomplete managed includes after a refresh. This also runs local Git configuration unless `SKIP_GIT_CONFIG=1` |
| `just benchmark` | Compare warm Bash startup with and without the overlay in a temporary home. Set `BENCH_RUNS` to change the default of 15 runs |
| `./bootstrap.sh --uninstall-omarchy --dry-run` | Preview managed links, hook removal and backup restoration |
| `just uninstall-omarchy` | Remove the managed overlay and restore recorded backups. Installed packages, local Git settings and `local.sh` stay in place |

Symlinked Bash and Git configuration files are left untouched. If you manage them elsewhere, add the includes there. Git configuration is validated before editing. The SSH tint calls Omarchy’s existing SSH function so terminal cleanup and automatic reconnect remain available even with `SSH_THEME_ENABLED=0`. The optional ble.sh installation leaves replacement conflicts to the package manager and never explicitly removes the existing package.

## WSL

Auto-detected via `/proc/version`. WSL-specific behavior adjusts the bootstrap to work within the Windows Subsystem for Linux constraints.

- **Skips** SSH server and font installation (use the Windows host for these)
- **Configures** Git to use the Windows Credential Manager
- **Installs** `wslu` for Windows integration utilities
- **Installs** Azure CLI via the dedicated apt-based installer

::: tip Fonts on WSL
Since WSL runs inside a Windows terminal, install fonts on the **Windows side**. The dotfiles Windows bootstrap or a manual MesloLGS NF install handles this.
:::

## macOS

Uses **Homebrew** and a declarative `install/Brewfile` for most tools. If `brew` is missing on Apple Silicon (`arm64`), `install/macos.sh` installs Homebrew from a commit-pinned, SHA256-verified installer script (on Intel Macs, install Homebrew manually into `/usr/local` first).

- All CLI tools come from Homebrew except GitHub Copilot CLI, which mise installs from npm (to avoid colliding with the AWS Copilot CLI preinstalled on GitHub runners)
- **MesloLGS NF** fonts are downloaded directly into `~/Library/Fonts` and SHA256-verified by `install/fonts.sh`
- Includes **Ghostty**, **Zed**, and **VS Code Insiders** casks (set `SKIP_MACOS_GUI_APPS=1` to skip GUI apps on headless/CI machines)
- Shell startup loads Homebrew's `PATH`, `fpath` (`site-functions`), and keg-only `rustup` binaries without spawning `brew shellenv`
- Optional system defaults automation:

```bash
APPLY_MACOS_DEFAULTS=1 ./bootstrap.sh
```

### macOS Defaults

When `APPLY_MACOS_DEFAULTS=1` is set, bootstrap configures:

| Area | What changes |
|------|-------------|
| **Finder** | Show hidden files, file extensions, status bar, path bar, list view |
| **Dock** | Autohide enabled, smaller icons, scale minimize |
| **Keyboard** | Fast key repeat rate, press-and-hold accent picker disabled globally |
| **Screenshots** | PNG format, no shadow, saved to `~/Screenshots` |
| **Safari** | Full URL + Develop menu (skipped softly without Full Disk Access) |

::: warning
macOS defaults require a logout or restart to take full effect.
:::

## Windows (PowerShell 7+)

Parallel bootstrap flow using `winget` and PowerShell modules.

- Installs tools via **winget** (idempotent — safe to re-run)
- Links dotfiles with **symlinks/junctions**; falls back to **managed copies** when restricted
- Managed copies are tracked via **`.dotfiles-managed`** sidecar markers
- Each agent uses the same source file, `ai/.agents/instructions.md`. Rerun `bootstrap.ps1` to refresh managed copies after you edit the file.
- Configures **Starship** prompt, **PSReadLine** predictions, and **module lazy-loading**

::: tip Managed-copy fallback
When symlinks or junctions aren't available (e.g., no developer mode), bootstrap copies the file and places a `.dotfiles-managed` marker next to it. Re-running bootstrap updates managed copies automatically.
:::
