<div align="center">

# Dotfiles

**One command. Any platform. Idempotent, SHA256-verified, and CI-tested.**

[![Lint](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml/badge.svg)](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml)
[![Bootstrap](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml/badge.svg)](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml)
![Platforms](https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20Windows%20%7C%20WSL-blue)
![Shell](https://img.shields.io/badge/shell-Zsh%20%2B%20Bash%20%2B%20PowerShell-green)

**[Documentation](https://kariha70.github.io/dotfiles/)**

</div>

---

Cross-platform dotfiles managed with [GNU Stow](https://www.gnu.org/software/stow/) on Linux and macOS, and PowerShell link helpers on Windows. Bootstrap installs CLI tools, language runtimes, shell configurations, and shared agent instructions with SHA256 verification and automated CI checks on every push.

## Quick start

```bash
# Linux, macOS, and WSL
git clone https://github.com/kariha70/dotfiles.git ~/dotfiles
cd ~/dotfiles && ./bootstrap.sh
```

```powershell
# Windows (PowerShell 7+)
git clone https://github.com/kariha70/dotfiles.git $HOME\dotfiles
Set-Location $HOME\dotfiles
pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\bootstrap.ps1
```

Restart your shell after bootstrap finishes.

## What is inside

### 30+ CLI tools

| Category | Tools |
|----------|-------|
| **Files and navigation** | [eza](https://github.com/eza-community/eza), [zoxide](https://github.com/ajeetdsouza/zoxide), [fd](https://github.com/sharkdp/fd), [yazi](https://github.com/sxyazi/yazi), [superfile](https://github.com/yorukot/superfile), [fzf](https://github.com/junegunn/fzf) |
| **Search and view** | [ripgrep](https://github.com/BurntSushi/ripgrep), [bat](https://github.com/sharkdp/bat), [glow](https://github.com/charmbracelet/glow), [tldr (`tealdeer`)](https://tldr.sh/) |
| **Data and text** | [jq](https://jqlang.org/), [Miller (`mlr`)](https://miller.readthedocs.io/) |
| **Git** | [delta](https://github.com/dandavison/delta), [lazygit](https://github.com/jesseduffield/lazygit), [gh](https://cli.github.com/) |
| **System and monitoring** | [btop](https://github.com/aristocratos/btop), [bottom](https://github.com/ClementTsang/bottom), [procs](https://github.com/dalance/procs), [dust](https://github.com/bootandy/dust), [duf](https://github.com/muesli/duf), [fastfetch](https://github.com/fastfetch-cli/fastfetch) |
| **Networking** | [HTTPie](https://httpie.io/cli), [xh](https://github.com/ducaale/xh), [gping](https://github.com/orf/gping) |
| **Development and operations** | [just](https://github.com/casey/just), [hyperfine](https://github.com/sharkdp/hyperfine), [direnv](https://direnv.net/), [age](https://github.com/FiloSottile/age) |
| **Cloud and Kubernetes** | [Azure CLI](https://learn.microsoft.com/cli/azure/), [kubectl](https://kubernetes.io/docs/reference/kubectl/), [helm](https://helm.sh/) |
| **AI coding** | [Herdr](https://herdr.dev/), [Codex CLI](https://developers.openai.com/codex/cli/), [Claude Code](https://docs.anthropic.com/en/docs/claude-code/), [GitHub Copilot CLI](https://docs.github.com/en/copilot/how-tos/copilot-cli/), [Pi](https://pi.dev/) |
| **Shell and editor** | [Neovim](https://neovim.io/) (LazyVim), [tmux](https://github.com/tmux/tmux), [atuin](https://github.com/atuinsh/atuin), [starship](https://starship.rs/) |

### Development runtimes

| Runtime | Linux and macOS | Windows |
|---------|-----------------|---------|
| **Node.js** | [mise](https://mise.jdx.dev/) (pinned global default, per-project via `mise.toml`) | [nvm-windows](https://github.com/coreybutler/nvm-windows) via winget |
| **Bun** | Official installer or Homebrew | Standalone `install/bun.ps1` via winget (not invoked by `bootstrap.ps1`) |
| **Go** | [mise](https://mise.jdx.dev/) (pinned global default, per-project via `mise.toml`) | winget |
| **Rust** | [rustup](https://rustup.rs/) with stable toolchain | rustup via winget |
| **Python** | [uv](https://github.com/astral-sh/uv) | winget |

### Shell experience

| Area | Linux and macOS (default profile) | Windows |
|------|-----------------------------------|---------|
| **Shell** | Standalone Zsh (direct plugins, no Oh My Zsh runtime) | PowerShell 7+ |
| **Prompt** | Powerlevel10k | Starship |
| **History** | Atuin (synced and searchable) | Atuin and PSReadLine |
| **Completions** | Audited `compinit`, Homebrew `site-functions`, mtime-cached `kubectl`, `helm`, and `gh` | PSFzf and Terminal-Icons |
| **Plugins and helpers** | `zsh-autosuggestions`, `zsh-syntax-highlighting`, cached `fzf` init, Git aliases, `extract`, and `web_search` | PSFzf and Terminal-Icons |
| **Runtime loading** | mise shims (0 ms startup; `DOTFILES_MISE_MODE=activate` opt-in) | Modules deferred to first idle |

## Platform details

<details>
<summary><strong>Linux (Ubuntu 24.04+ and Arch Linux)</strong></summary>

Bootstrap uses `apt` on Ubuntu and `pacman` on Arch Linux. Arch packages come from the signed official repositories. On Ubuntu, base tools come from `apt`, fast-moving tools (`fzf`, `bat`, `fd`, `hyperfine`, `tmux`, `just`, `delta`, `zoxide`, `lazygit`, `Neovim`, and others) come from SHA256-verified pinned upstream releases, and `gh` comes from GitHub's official apt repository. Rerunning bootstrap upgrades any pinned tool older than its pin.

- Stows `bash`, `git`, `vim`, `zsh`, `tmux`, `nvim`, and `ai`.
- Sets Zsh as the default login shell.
- Installs and enables the SSH server on native Linux.
- Ubuntu direct downloads support `x86_64` and `arm64`. Official Arch Linux support targets `x86_64`.

</details>

<details>
<summary><strong>Omarchy</strong></summary>

Auto-detected via `/usr/share/omarchy/default/bash/rc`. [Omarchy](https://omarchy.org/) ships Bash with Starship, `mise`, `zoxide`, `fzf`, `eza`, LazyVim, `tmux`, fonts, Node.js, `uv`, and `herdr` and `pi` wired into its themes. The Omarchy profile leaves those untouched and layers personal config on top:

- Keeps Bash and Omarchy's `~/.bashrc`, `~/.config/git/config`, Neovim, and tmux configs.
- Installs extras with `omarchy pkg add`, Go and Bun with `mise` or `omarchy install dev-env`, and on-demand AI CLIs (`claude`, `codex`, `copilot`) with `omarchy install ai cli`.
- Stows only the `omarchy/` overlay package (`~/.config/shell/personal.sh`, `~/.config/git/dotfiles.gitconfig`, `~/.config/starship/dotfiles.toml`, shared Atuin and ripgrep configs, and shared agent instructions) and includes them from Omarchy's files.
- Brings Atuin, `extract`, `web_search`, and non-conflicting Git aliases to Bash. `OMARCHY_BLESH=1` adds `ble.sh` autosuggestions and syntax highlighting.
- Skips `install/ohmyzsh.sh` (standalone Zsh plugins and Powerlevel10k), MesloLGS NF fonts, changing the login shell to Zsh, and the SSH server.

Run `just dry-run` to preview changes, `just doctor` to check the installation, and `just restow` to repair missing links and includes. `just benchmark` compares Bash startup with the stock Omarchy shell. Preview removal with `./bootstrap.sh --uninstall-omarchy --dry-run` before running `just uninstall-omarchy`.

See [docs/guide/platforms.md](docs/guide/platforms.md#omarchy) for package groups, migration, and backup behavior. Set `DOTFILES_PROFILE=default` to force the full profile.

</details>

<details>
<summary><strong>WSL (Windows Subsystem for Linux)</strong></summary>

Auto-detected via `/proc/version`. WSL behavior:

- Skips SSH server setup and font installation (install fonts on the Windows host).
- Configures Git in `~/.gitconfig.local` to use Windows Credential Manager.
- Installs `wslu` for Windows integration.
- Installs Azure CLI via the apt-based installer.

</details>

<details>
<summary><strong>macOS</strong></summary>

Uses Homebrew and `install/Brewfile` for most tools. If `brew` is missing on Apple Silicon (`arm64`), `install/macos.sh` installs Homebrew from a commit-pinned, SHA256-verified installer script. Intel Macs require a preinstalled `/usr/local` Homebrew (or explicit `HOMEBREW_INSTALLER_URL` and `HOMEBREW_INSTALLER_SHA256`).

- All CLI tools come from Homebrew except GitHub Copilot CLI, which `mise` installs from npm to avoid colliding with the AWS Copilot CLI preinstalled on GitHub Actions runners.
- MesloLGS NF fonts are downloaded into `~/Library/Fonts` and SHA256-verified by `install/fonts.sh`.
- Includes Ghostty, Zed, and VS Code Insiders casks (skip with `SKIP_MACOS_GUI_APPS=1`).
- Optional system defaults automation:

  ```bash
  APPLY_MACOS_DEFAULTS=1 ./bootstrap.sh
  ```

  Configures General UI, Finder, Dock, keyboard repeat, screenshots (`PNG` to `~/Screenshots`), Safari (when Full Disk Access is granted), Terminal.app UTF-8, Activity Monitor, and TextEdit.

</details>

<details>
<summary><strong>Windows (PowerShell 7+)</strong></summary>

Bootstrap flow using `winget` and PowerShell modules:

- Checks all enabled groups in `install/packages.psd1` against one WinGet inventory per run.
- Links dotfiles with symlinks or junctions, falling back to managed copies when restricted.
- Tracks managed copies with `.dotfiles-managed` sidecar markers so reruns refresh them.
- Initializes Atuin before the first command and loads PSFzf on the first `Ctrl+T`. [Windows profile options](docs/guide/configuration.md#windows-profile-options) cover the faster Starship prompt, Terminal-Icons, and script shortcuts.

</details>

## Configuration

GNU Stow and Python 3.8+ are required for Unix configuration changes. The default bootstrap installs both. Omarchy provides Python and installs Stow through its package manager.

### Environment variables

| Variable | Effect |
|----------|--------|
| `ONLY_STOW=1` | Skip package and runtime installers. Stow and post-stow configuration still run (also accepted on Windows as an alias for `ONLY_LINK=1`) |
| `ONLY_LINK=1` | Windows only: skip package and runtime installers, link dotfiles, and run `install/git-config.ps1` |
| `SKIP_<STEP>=1` | Skip a specific step (see the full list below) |
| `APPLY_MACOS_DEFAULTS=1` | Opt in to macOS system preferences |
| `DISABLE_MACOS_QUARANTINE=1` | Opt in (with `APPLY_MACOS_DEFAULTS=1`) to disable macOS download quarantine dialogs (`LSQuarantine`) |
| `EXTRA_TOOLS="pkg1 pkg2"` | Additional apt or pacman packages to install |
| `EXTRA_CONFLICT_FILES="path1"` | Extra `$HOME`-relative files to back up before stowing |
| `BREWFILE_PATH=/path` | Override the macOS Brewfile path |
| `SKIP_MACOS_GUI_APPS=1` | Skip macOS GUI app casks (`ghostty`, `visual-studio-code@insiders`, `zed`) |
| `BREW_CLEANUP=1` | Remove unlisted Homebrew packages |
| `BREW_UPDATE=1` | Force `brew update` even when the 24-hour cache stamp is fresh (`BREW_SKIP_UPDATE=1` skips it; `BREW_UPDATE_MAX_AGE_SECONDS` changes the interval) |
| `UPGRADE_PACKAGES=1` | Also upgrade already-installed apt, Homebrew, and winget packages |
| `GIT_FROM_PPA=1` | Ubuntu only: install Git from the [git-core PPA](https://launchpad.net/~git-core/+archive/ubuntu/ppa) |
| `UPDATE_ZSH_DEPS=1` | Refresh pinned standalone Zsh plugin and Powerlevel10k checkouts (`ZSH_DATA_DIR` overrides `~/.local/share/zsh`) |
| `DOTFILES_PROFILE=default\|omarchy` | Force the default profile or the Omarchy profile (auto-detected by default) |
| `OMARCHY_GROUPS="terminal development kubernetes ai azure"` | Select optional Omarchy groups. All five are enabled by default. Use `""` for core only |
| `OMARCHY_BLESH=1` | Omarchy: install `ble.sh` 0.4 (`blesh-git`) from the AUR |
| `OMARCHY_DEV_ENVS="go bun"` | Omarchy development runtimes. Existing global `mise` versions are respected. Use `""` for none |
| `OMARCHY_AI_CLIS="claude codex copilot"` | Omarchy: AI coding CLIs installed with `omarchy install ai cli` (`""` for none) |
| `DOTFILES_STARSHIP=0` | Omarchy: keep Omarchy's default Starship prompt instead of `~/.config/starship/dotfiles.toml` |
| `DOTFILES_BLESH=0` | Omarchy: disable loading `ble.sh` at Bash startup even if installed |
| `AUTO_INSTALL_STOW=0` | Disable automatic `stow` installation when `stow` is missing during the stow step |
| `DOTFILES_MISE_MODE=shims\|activate` | Default `shims` (0 ms shell startup). Set `activate` for full `mise activate` with automatic per-directory `[env]` hooks |
| `SSH_THEME_ENABLED=0` | Disable temporary OSC 10, 11, and 12 terminal tinting during interactive `ssh` sessions (`SSH_THEME_FOREGROUND`, `SSH_THEME_BACKGROUND`, and `SSH_THEME_CURSOR` override `#RRGGBB` colors) |

<details>
<summary><strong>All SKIP flags</strong></summary>

**Linux and macOS** (`SKIP_<STEP>=1`):
`MACOS`, `PACKAGES`, `GIT_PPA`, `GH`, `SSH`, `OHMYZSH`, `FONTS`, `MISE`, `BUN`, `RELEASE_TOOLS`, `TMUX`, `NEOVIM`, `EZA`, `UV`, `AZURE_CLI`, `AI_TOOLS`, `RUST`, `WSL`, `MACOS_DEFAULTS`, `STOW`, `GIT_CONFIG`, `GIT_SIGNING`, `GIT_CREDENTIALS`, `SHELL`

**Omarchy profile** (`SKIP_<STEP>=1`):
`OMARCHY`, `RUST`, `AZURE_CLI`, `STOW`, `GIT_CONFIG`, `OMARCHY_CONFIG` (plus `SKIP_GH=1`, checked inside `install/omarchy.sh` when the `development` group is active)

**Individual release tools**:
`SKIP_<TOOL>=1`, such as `SKIP_LAZYGIT` or `SKIP_FZF` (see `RELEASE_TOOLS` in `install/lib/releases.sh`).

**Windows** (`SKIP_<STEP>=1`):
`PACKAGES`, `GIT_TOOLS`, `NVM`, `AI_TOOLS`, `RUST`, `FONTS`, `EXTRAS`, `PROFILE`, `LINK` (or `STOW`), `GIT_CONFIG`, `GIT_SSH`, `GIT_SIGNING`, `GIT_CREDENTIALS`

</details>

### Local shell overrides

Put machine-specific, untracked exports, aliases, or tokens in:

- **Linux, macOS, and Omarchy**: `~/.config/shell/local.sh` (sourced last by `common.sh` and `personal.sh`)
- **Windows (PowerShell)**: `~/.config/powershell/local.ps1` (sourced last by `Microsoft.PowerShell_profile.ps1`)

### Shared agent instructions

Bootstrap links [shared writing instructions](ai/.agents/instructions.md) for Codex, Claude Code, GitHub Copilot CLI, Antigravity, and OpenCode on all supported platforms. Agents apply `unslop` to all prose, including replies and progress updates, and `technical-writing` to documentation, pull request descriptions, and commit messages.

The default Unix profile stows the `ai` package. Omarchy links the same file through its overlay.

On Omarchy, keep your local instructions in `~/.agents/AGENTS.md`. The shared instructions tell agents to read that file at the start of each session. Bootstrap backs up existing agent links to that file and restores them on uninstall. You can edit your local instructions without rerunning bootstrap.

Windows links each agent to `ai/.agents/instructions.md` and falls back to managed copies when symlinks are blocked. Rerun `bootstrap.ps1` after editing the shared instructions to refresh managed copies.

Install both skills separately in each environment where you run agents (requires `npx`):

```bash
npx skills add cursor/plugins -g --skill unslop technical-writing
```

Update both skills with:

```bash
npx skills update -g unslop technical-writing
```

Start a new session after updating skills. You do not need to rerun bootstrap. In Copilot CLI, run `/instructions` to confirm it loaded `~/.copilot/copilot-instructions.md`. The repository's `.github/copilot-instructions.md` still applies to this project.

T3 Code stores Antigravity profiles separately under `~/.t3/userdata/providers/antigravity/`. For each profile you use, symlink its `config/AGENTS.md` to `~/.agents/instructions.md` once.

### Git identity

Identity, signing key, and `delta` settings live in one file shared by every profile, `~/.config/git/dotfiles.gitconfig`. The default profile's `~/.gitconfig` includes it and adds editor, ignore file, color, and alias settings. The shared file includes `~/.gitconfig.local` for machine-specific overrides and `~/.gitconfig.accounts` last for multi-account `includeIf` routing. Both override files are untracked.

Bootstrap automatically configures these entries in `~/.gitconfig.local`:

- **Windows OpenSSH for Git**: on Windows, sets `core.sshCommand` to Windows OpenSSH so Git can use the 1Password Windows SSH agent pipe (`SKIP_GIT_SSH=1` to disable).
- **1Password SSH signing**: when `op-ssh-sign` is detected, enables `gpg.format=ssh` commit signing (`SKIP_GIT_SIGNING=1` to disable).
- **GitHub credential helper**: when `gh` is detected, configures it as the HTTPS credential helper (`SKIP_GIT_CREDENTIALS=1` to disable).

```ini
# ~/.gitconfig.local (machine-specific overrides)
[user]
    name = Your Name
    email = you@example.com
```

```ini
# ~/.gitconfig.accounts (per-directory and per-remote account overrides)
[includeIf "gitdir/i:~/Source/github.com/<username>/"]
    path = ~/.gitconfig-<username>
```

### Adding new config modules

```bash
mkdir -p alacritty/.config/alacritty
cp ~/.config/alacritty/alacritty.toml alacritty/.config/alacritty/alacritty.toml
# Add "alacritty" to STOW_DIRS and its paths to CONFLICT_FILES in bootstrap.sh, then:
stow -v -R -t "$HOME" -d "$(pwd)" alacritty
```

## Aliases and key bindings

Unix aliases are split between `bash/.config/shell/aliases-common.sh` (shared by Bash, Zsh, and Omarchy) and `bash/.bash_aliases` (default profile only). Windows mirrors the cross-platform subset in `windows/powershell/Microsoft.PowerShell_profile.ps1`. See [docs/reference/aliases.md](docs/reference/aliases.md) for the complete platform matrix.

<details>
<summary><strong>File navigation (eza)</strong></summary>

| Alias | Unix | Windows |
|-------|------|---------|
| `ls` | `eza` (default profile only) | `eza` |
| `ll` | `eza -lah --group-directories-first --icons=auto` | `eza -al --icons --git` |
| `la` | `eza -a --group-directories-first --icons=auto` | `eza -a --icons` |
| `l` | `eza -F --group-directories-first --icons=auto` | Not defined |
| `lt` | `eza --tree --level=2 --icons` (default profile only) | `eza --tree --level=2 --icons` |

</details>

<details>
<summary><strong>Git shortcuts</strong></summary>

| Alias | Command |
|-------|---------|
| `g` | `git` (default Unix profile and Windows; Omarchy defines its own) |
| `gs` | `git status` |
| `ga` | `git add` (default Unix profile and Windows; Omarchy defines its own) |
| `gc`, `gcm` | `git commit`, `git commit -m` |
| `gd` | `git diff` (rendered by delta with side-by-side view; Omarchy defines its own) |
| `gco` | `git checkout` |
| `gb` | `git branch` |
| `gl` | Pretty graph `git log` |
| `gp` | `git pull` |
| `lg` | `lazygit` |

</details>

<details>
<summary><strong>Tools and navigation</strong></summary>

| Alias or function | Command | Platforms |
|-------------------|---------|-----------|
| `v`, `vim` | `nvim` (Neovim with LazyVim) | All |
| `y` | `yazi` wrapper (changes directory on exit) | All |
| `cat` | `bat` (or `batcat`) | All |
| `z <path>`, `zi` | `zoxide` jump and interactive picker | All |
| `fp`, `fe` | Fuzzy find files with `bat` preview, fuzzy find environment variables | Unix |
| `t`, `ta`, `tn` | `tmux`, `tmux attach -t`, `tmux new -s` (`t` is default profile only) | Unix |
| `c` | `clear` (default profile only) | Unix |
| `..`, `...` | `cd ..`, `cd ../..` | Default Unix profile, Windows |
| `k` | `kubectl` | All |
| `py`, `mkdir`, `grep` | `python3`, `mkdir -p`, `grep --color=auto` | Unix |
| `extract`, `google`, `ddg` | Archive extraction and web search helpers | Unix |
| `code-p`, `code-w` | VS Code Insiders profile launchers | All |

</details>

<details>
<summary><strong>Key bindings</strong></summary>

| Binding | Action |
|---------|--------|
| `Ctrl+R` | Shell history search (Atuin) |
| `Ctrl+T` | Fuzzy file finder (`fzf` on Unix, PSFzf on Windows) |
| `Ctrl+A` | tmux prefix (replaces `Ctrl+B`) |
| `Prefix + r` | Reload `~/.tmux.conf` |
| `Prefix + \|`, `Prefix + -` | Split tmux pane horizontally or vertically in the current directory |
| `Prefix + H`, `J`, `K`, `L` | Resize tmux pane |
| `Prefix + S` | Toggle `synchronize-panes` |

</details>

## Security

Directly downloaded release assets, fonts, apt keyrings, and installer scripts are verified against repository-pinned SHA256 checksums. If a checksum is missing or does not match, the installer exits immediately with no fallback. Package-manager installs (`apt`, `pacman`, Homebrew, `winget`, and `mise`-managed npm CLIs, which install `latest` without repository SHA256 pins) rely on their respective package managers' integrity checks.

Pinned versions and checksums live in `install/versions.env` (Bash) and `install/versions.ps1` (PowerShell). Refresh and validate them with:

```bash
bash scripts/bump-versions.sh       # Refresh Bash and PowerShell pins
bash scripts/check-version-pins.sh  # Validate required pins and file parity
```

The Bash updater runs on Ubuntu, Arch Linux, and macOS. `scripts/bump-versions.ps1` re-syncs `install/versions.ps1` from an existing `install/versions.env` without downloading release assets again.

Export `GITHUB_TOKEN` (or `GH_TOKEN`) before running the updater to avoid GitHub API rate limits. The updater also falls back to the newest compatible release when an upstream project's latest release is missing required assets.

```bash
export GITHUB_TOKEN="$(gh auth token)"
bash scripts/bump-versions.sh
```

<details>
<summary><strong>Full checksum inventory</strong></summary>

| Environment variable | Secures |
|----------------------|---------|
| `<TOOL>_VERSION` and `<TOOL>_SHA256_{x86_64,arm64}` | Pinned release assets listed in `install/lib/releases.sh`: `just`, `lazygit`, `fzf`, `zoxide`, `delta`, `bat`, `fd`, `hyperfine`, `glow`, `fastfetch`, `atuin`, `yazi`, `superfile`, `herdr`, `mise`, and `neovim` (`tmux` uses `TMUX_SHA256_any` for its source tarball) |
| `HERDR_WINDOWS_PREVIEW_TAG`, `HERDR_WINDOWS_ASSET`, `HERDR_WINDOWS_BINARY_SHA256_x86_64` | Windows Herdr preview build installed by `install/herdr.ps1` |
| `NODE_VERSION`, `GO_VERSION` | Runtimes installed by `mise`, which verifies their upstream checksums |
| `RUSTUP_INSTALLER_SHA256`, `UV_INSTALLER_SHA256`, `BUN_INSTALLER_SHA256`, `HOMEBREW_INSTALLER_SHA256`, `AZURE_CLI_APT_INSTALLER_SHA256` | Upstream installer scripts |
| `GH_APT_KEYRING_SHA256` | GitHub CLI apt repository keyring |
| `MESLO_*_TTF_SHA256` | MesloLGS NF fonts (4 variants) |
| `EZA_KEY_FINGERPRINT` | `eza` apt repo GPG key |
| `GIT_CORE_PPA_KEY_FINGERPRINT` | `git-core` PPA GPG key (opt-in) |
| `HOMEBREW_INSTALL_REF`, `ZSH_*_REF`, `POWERLEVEL10K*_REF` | Pinned Git commits (`Homebrew/install`, Zsh plugins, `powerlevel10k`, and `powerlevel10k-media`) |

</details>

## Continuous integration

Four GitHub Actions workflows run automatically:

| Workflow | What it checks |
|----------|----------------|
| [Lint](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml) | ShellCheck, PSScriptAnalyzer, version-pin validation, and cross-platform CLI parity |
| [Bootstrap](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml) | Full bootstrap, tool and symlink checks, relocation and profile tests, and a second idempotency run on Ubuntu 24.04, Ubuntu 26.04, Arch Linux, and macOS. On Windows, runs `test-agent-instructions.ps1`, a smoke run of `bootstrap.ps1` with installer and link steps skipped, and PowerShell syntax checks |
| [Bump Versions](https://github.com/kariha70/dotfiles/actions/workflows/bump-versions.yml) | Weekly automated pull request refreshing `install/versions.env` and `install/versions.ps1` |
| [Deploy Docs](https://github.com/kariha70/dotfiles/actions/workflows/pages.yml) | Builds the VitePress site and deploys it to GitHub Pages |

## Project structure

```text
dotfiles/
├── justfile                        # Maintenance recipes (lint, test, restow, bump, doctor)
├── bootstrap.sh                    # Linux and macOS entry point
├── bootstrap.ps1                   # Windows entry point
├── package.json                    # VitePress documentation scripts
│
├── ai/                             # Shared writing instructions for coding agents (stowed to ~/)
├── bash/                           # Bash config and shared shell layers (stowed to ~/)
│   ├── .bashrc
│   ├── .bash_aliases               # Default-profile aliases (Bash and Zsh)
│   └── .config/
│       ├── atuin/config.toml       # Shared Atuin settings (symlinked into omarchy/ and linked on Windows)
│       ├── ripgreprc               # Shared ripgrep defaults (via RIPGREP_CONFIG_PATH)
│       └── shell/
│           ├── common.sh           # Interactive layer shared by Bash and Zsh
│           ├── aliases-common.sh   # Non-conflicting aliases shared with omarchy/
│           ├── functions.sh        # y, extract, web_search, caching (shared with omarchy/)
│           ├── ssh-theme.sh        # Interactive SSH OSC tint wrapper (shared with omarchy/)
│           ├── homebrew.sh         # Static Homebrew PATH and fpath setup (Bash and Zsh)
│           └── mise-activate.sh    # mise runtime activation (Bash and Zsh)
│
├── zsh/                            # Zsh config (stowed to ~/)
│   ├── .zshrc                      # Standalone Zsh: Powerlevel10k, plugins, audited compinit
│   └── .zlogin
│
├── git/                            # Git config (stowed to ~/)
│   ├── .gitconfig                  # Includes dotfiles.gitconfig; editor, ignore file, aliases
│   ├── .config/git/
│   │   └── dotfiles.gitconfig      # Identity, signing key, delta (shared with omarchy/)
│   └── .gitignore_global
│
├── vim/                            # Vim config (stowed to ~/)
│   └── .vimrc
│
├── nvim/                           # Neovim config (stowed to ~/.config/nvim)
│   └── .config/nvim/
│       ├── init.lua                # LazyVim entry point
│       ├── lazy-lock.json          # Locked plugin versions
│       └── lua/plugins/            # Custom plugin specs
│
├── omarchy/                        # Omarchy profile overlays (stowed to ~/ on Omarchy only)
│   ├── .agents/, .claude/, .codex/, .copilot/, .gemini/, .config/opencode/  # Symlinks to ai/
│   └── .config/
│       ├── atuin/config.toml       # Symlink to bash/.config/atuin/config.toml
│       ├── ripgreprc               # Symlink to bash/.config/ripgreprc
│       ├── shell/
│       │   ├── blesh.sh            # Optional ble.sh and Starship integration
│       │   ├── personal.sh         # Personal Bash layer, sourced from Omarchy's ~/.bashrc
│       │   ├── aliases-common.sh   # Symlink to bash/.config/shell/aliases-common.sh
│       │   ├── functions.sh        # Symlink to bash/.config/shell/functions.sh
│       │   └── ssh-theme.sh        # Symlink to bash/.config/shell/ssh-theme.sh
│       ├── starship/dotfiles.toml  # One-line Starship prompt (via STARSHIP_CONFIG)
│       └── git/
│           ├── dotfiles.gitconfig  # Symlink to git/.config/git/dotfiles.gitconfig
│           └── ignore              # Symlink to git/.gitignore_global
│
├── tmux/                           # tmux config (stowed to ~/)
│   └── .tmux.conf                  # Ctrl+A prefix, mouse, vi keys, renumber
│
├── windows/                        # Windows-only configs (linked by bootstrap.ps1)
│   ├── powershell/
│   │   └── Microsoft.PowerShell_profile.ps1
│   └── starship.toml
│
├── install/                        # Modular installers
│   ├── lib/
│   │   ├── helpers.sh              # Bash platform detection, downloads, install_release
│   │   ├── releases.sh             # Pinned release assets (URLs and pin names)
│   │   ├── omarchy.sh              # Omarchy group, runtime, and agent options
│   │   ├── stow.py                 # Stow planning, backups, profile migration, rollback
│   │   ├── hooks.py                # Managed Bash and Git includes for Omarchy
│   │   └── helpers.ps1             # PowerShell winget wrapper and link helpers
│   ├── versions.env                # Pinned versions and SHA256 checksums
│   ├── versions.ps1                # PowerShell version definitions
│   ├── Brewfile                    # macOS Homebrew manifest
│   ├── npm-globals.txt             # Global npm CLIs installed via mise
│   ├── macos.sh, macos-defaults.sh
│   ├── packages.sh                 # Base apt and pacman packages
│   ├── release-tools.sh            # Pinned CLI releases
│   ├── ohmyzsh.sh, fonts.sh
│   ├── gh.sh, git-ppa.sh, eza.sh, tmux.sh, neovim.sh
│   ├── mise.sh, bun.sh, rust.sh, uv.sh, ai-tools.sh
│   ├── azure-cli.sh, ssh.sh, wsl.sh
│   ├── git-config.sh, default-shell.sh
│   ├── omarchy.sh, omarchy-config.sh
│   └── *.ps1                       # Windows installers (winget-based)
│
├── scripts/
│   ├── bump-versions.sh            # Update versions and checksums
│   ├── bump-versions.ps1           # Sync PS versions from versions.env
│   ├── check-version-pins.sh       # Validate pins (CI)
│   ├── check-tool-parity.sh        # Cross-platform CLI parity check (CI)
│   ├── check-installed-versions.sh # Installed tools match pins (CI)
│   ├── doctor.sh                   # Check installed Omarchy overlay and collisions
│   ├── omarchy-shell.sh            # Benchmark Omarchy Bash startup
│   ├── snapshot-home.py            # Home directory state snapshot helper
│   ├── import-npm-globals.sh       # Copy nvm globals into npm-globals.txt
│   ├── arch-smoke-test.sh          # Arch bootstrap and idempotency test
│   ├── test-default-profile.sh     # Default profile test in a disposable home
│   ├── test-omarchy-profile.sh     # Omarchy profile test in a disposable home
│   ├── test-omarchy-installer.sh   # Omarchy installer unit tests
│   ├── test-omarchy-lifecycle.sh   # Omarchy migration and uninstall tests
│   ├── test-stow-relocation.sh     # Repository relocation test
│   └── test-agent-instructions.ps1 # Windows agent instruction linking test
│
├── docs/                           # VitePress documentation site
├── .github/
│   ├── workflows/
│   │   ├── lint.yml                # ShellCheck, PSScriptAnalyzer, pins, parity
│   │   ├── bootstrap.yml           # Cross-platform smoke tests
│   │   ├── bump-versions.yml       # Weekly version bump PR
│   │   └── pages.yml               # GitHub Pages docs deploy
│   ├── copilot-instructions.md     # GitHub Copilot context
│   └── PSScriptAnalyzerSettings.psd1
│
├── .shellcheckrc
├── AGENTS.md                       # AI assistant and contributor guidelines
└── LICENSE
```

## Contributing

See [AGENTS.md](AGENTS.md) for repository conventions, coding style, and testing expectations, and [.github/copilot-instructions.md](.github/copilot-instructions.md) for GitHub Copilot context.

Key rules:

- Start every Bash script with `set -e` and `set -o pipefail`.
- Hard-source `install/lib/helpers.sh` in every installer. Never inline platform detection.
- Run `just lint` and `just test` before committing.
- Verify changes on both a fresh install and a rerun (idempotency).
- Use `feat:`, `fix:`, `chore:`, `perf:`, `refactor:`, or `docs:` commit prefixes in imperative mood.

## Post-install notes

- **Powerlevel10k**: the config wizard runs on first Zsh launch. Run `p10k configure` to reconfigure it later.
- **Node.js and Go**: pinned versions are global `mise` defaults. Pin a project with `mise use node@22`, which writes `mise.toml`. Add global npm CLIs to `install/npm-globals.txt` instead of running `npm install -g`. When migrating from `nvm`, run `scripts/import-npm-globals.sh` once per machine, then remove `~/.nvm`.
- **Rust**: restart your shell, then verify with `rustc --version`.
- **Remote SSH**: install MesloLGS NF on your local machine so icons render over SSH.
- **Agent skills**: install `unslop` and `technical-writing` with `npx skills add cursor/plugins -g --skill unslop technical-writing`.

---

<div align="center">
<sub>Managed with GNU Stow, PowerShell, and GitHub Actions.</sub>
</div>
