<div align="center">

# 🏠 Dotfiles

**One command. Any platform. A complete modern dev environment.**

[![Lint](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml/badge.svg)](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml)
[![Bootstrap](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml/badge.svg)](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml)
![Platforms](https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20Windows%20%7C%20WSL-blue)
![Shell](https://img.shields.io/badge/shell-Zsh%20%2B%20PowerShell-green)

📖 **[Documentation](https://kariha70.github.io/dotfiles/)**

</div>

---

Cross-platform dotfiles managed with [GNU Stow](https://www.gnu.org/software/stow/) (Linux/macOS) and PowerShell (Windows). Bootstrap a fresh machine into a fully configured development environment — idempotent, SHA256-verified, and CI-tested on every push.

## ⚡ Quick Start

```bash
# Linux / macOS / WSL
git clone https://github.com/kariha70/dotfiles.git ~/dotfiles
cd ~/dotfiles && ./bootstrap.sh
```

```powershell
# Windows (PowerShell 7+)
git clone https://github.com/kariha70/dotfiles.git $HOME\dotfiles
Set-Location $HOME\dotfiles
pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\bootstrap.ps1
```

Restart your shell and you're done. ✨

## 🧰 What's Inside

### 30+ Modern CLI Tools

> Every tool replaces a dated Unix default with something faster, prettier, or smarter.

| Category | Tools |
|----------|-------|
| **Files & Navigation** | [eza](https://github.com/eza-community/eza) · [zoxide](https://github.com/ajeetdsouza/zoxide) · [fd](https://github.com/sharkdp/fd) · [yazi](https://github.com/sxyazi/yazi) · [superfile](https://github.com/yorukot/superfile) · [fzf](https://github.com/junegunn/fzf) |
| **Search & View** | [ripgrep](https://github.com/BurntSushi/ripgrep) · [bat](https://github.com/sharkdp/bat) · [glow](https://github.com/charmbracelet/glow) · [tldr](https://tldr.sh/) |
| **Data & Text** | [jq](https://jqlang.org/) · [Miller (`mlr`)](https://miller.readthedocs.io/) |
| **Git** | [delta](https://github.com/dandavison/delta) · [lazygit](https://github.com/jesseduffield/lazygit) · [gh](https://cli.github.com/) |
| **System & Monitoring** | [btop](https://github.com/aristocratos/btop) · [bottom](https://github.com/ClementTsang/bottom) · [procs](https://github.com/dalance/procs) · [dust](https://github.com/bootandy/dust) · [duf](https://github.com/muesli/duf) · [fastfetch](https://github.com/fastfetch-cli/fastfetch) |
| **Networking** | [HTTPie](https://httpie.io/cli) · [xh](https://github.com/ducaale/xh) · [gping](https://github.com/orf/gping) |
| **Dev & Ops** | [just](https://github.com/casey/just) · [hyperfine](https://github.com/sharkdp/hyperfine) · [direnv](https://direnv.net/) · [age](https://github.com/FiloSottile/age) |
| **Cloud & K8s** | [Azure CLI](https://learn.microsoft.com/cli/azure/) · [kubectl](https://kubernetes.io/docs/reference/kubectl/) · [helm](https://helm.sh/) |
| **AI Coding** | [Herdr](https://herdr.dev/) · [Codex CLI](https://developers.openai.com/codex/cli/) · [Claude Code](https://docs.anthropic.com/en/docs/claude-code/) · [GitHub Copilot CLI](https://docs.github.com/en/copilot/how-tos/copilot-cli/) · [Pi](https://pi.dev/) |
| **Shell & Editor** | [Neovim](https://neovim.io/) (LazyVim) · [tmux](https://github.com/tmux/tmux) · [atuin](https://github.com/atuinsh/atuin) · [starship](https://starship.rs/) |

### Development Runtimes

| Runtime | Linux/macOS | Windows |
|---------|-------------|---------|
| **Node.js** | [mise](https://mise.jdx.dev/) (pinned LTS; per-project via `mise.toml`) | [nvm-windows](https://github.com/coreybutler/nvm-windows) via winget |
| **Bun** | Official installer / Homebrew | winget |
| **Go** | [mise](https://mise.jdx.dev/) (pinned; per-project via `mise.toml`) | winget |
| **Rust** | [rustup](https://rustup.rs/) + stable toolchain | rustup via winget |
| **Python** | [uv](https://github.com/astral-sh/uv) | winget |

### Shell Experience

| | Linux / macOS | Windows |
|---|---|---|
| **Shell** | Standalone Zsh (direct plugins, no OMZ overhead) | PowerShell 7+ |
| **Prompt** | Powerlevel10k | Starship |
| **History** | Atuin (synced, searchable) | Atuin + PSReadLine |
| **Completions** | Audited `compinit`, Homebrew `site-functions`, cached `kubectl`/`helm`/`gh` | PSFzf, Terminal-Icons |
| **Plugins** | autosuggestions, syntax-highlighting, cached `fzf`, curated Git aliases & `extract`/`web_search` | PSFzf, Terminal-Icons |
| **Module loading** | mise shims (0 ms startup; `DOTFILES_MISE_MODE=activate` opt-in) | Modules deferred to first idle |

## 🖥️ Platform Details

<details>
<summary><strong>🐧 Linux (Ubuntu 24.04+ and Arch Linux)</strong></summary>

Bootstrap uses `apt` on Ubuntu and `pacman` on Arch Linux. Arch-native packages come from the signed official repositories. On Ubuntu, base tools come from apt, while fast-moving tools (fzf, bat, fd, hyperfine, tmux, just, delta, zoxide, lazygit, Neovim, …) use SHA256-verified pinned upstream releases, and gh uses GitHub's official apt repository. Rerunning bootstrap upgrades any pinned tool older than its pin.

- The default profile stows `bash`, `git`, `vim`, `zsh`, `tmux`, `nvim`, and `ai`.
- Sets Zsh as the default login shell
- SSH server installed and enabled automatically
- Ubuntu direct downloads support both `x86_64` and `arm64`; official Arch Linux support targets `x86_64`

</details>

<details>
<summary><strong>🅾️ Omarchy</strong></summary>

Auto-detected. [Omarchy](https://omarchy.org/) already ships bash + starship, mise, zoxide, fzf, eza, LazyVim, tmux, fonts, Node.js, uv, and herdr/pi wired into its themes, so the **Omarchy profile** keeps them and only adds a personal layer:

- Keeps **bash** and Omarchy's own `~/.bashrc`, `~/.config/git/config`, Neovim, and tmux configs
- Installs extras with `omarchy pkg add`, Go/Bun with `omarchy install dev-env`, and on-demand AI CLIs (`claude`, `codex`, `copilot`) with `omarchy install ai cli`
- Stows only the `omarchy/` overlay package (`~/.config/shell/personal.sh`, `~/.config/git/dotfiles.gitconfig`, `~/.config/starship/dotfiles.toml`) and includes it from Omarchy's files
- Ports the zsh extras to bash (atuin, extract, web search, git aliases); `OMARCHY_BLESH=1` adds ble.sh autosuggestions and syntax highlighting
- Skips Oh My Zsh, Powerlevel10k, fonts, the zsh login shell, and the SSH server

Use `just dry-run` to preview changes, `just doctor` to check the installation, and `just restow` to repair missing links and includes. `just benchmark` compares Bash startup with the stock Omarchy shell. Preview removal with `./bootstrap.sh --uninstall-omarchy --dry-run` before using `just uninstall-omarchy`.

See [docs/guide/platforms.md](docs/guide/platforms.md#omarchy) for package groups, migration and backup behavior. `DOTFILES_PROFILE=default` forces the full profile.

</details>

<details>
<summary><strong>🪟 WSL (Windows Subsystem for Linux)</strong></summary>

Auto-detected via `/proc/version`. WSL-specific behavior:

- **Skips** SSH server and font installation (use Windows host)
- **Configures** Git to use Windows Credential Manager
- **Installs** `wslu` for Windows integration
- **Installs** Azure CLI via the dedicated apt-based installer

</details>

<details>
<summary><strong>🍎 macOS</strong></summary>

Uses Homebrew and a declarative `install/Brewfile` for most tools. If `brew` is missing on Apple Silicon (`arm64`), `install/macos.sh` installs Homebrew from a commit-pinned, SHA256-verified installer script (Intel Macs require a preinstalled `/usr/local` Homebrew). GitHub Copilot CLI is installed through mise/npm to avoid colliding with the AWS Copilot CLI preinstalled on GitHub runners.

- CLI tools come from Homebrew except GitHub Copilot CLI, which uses mise/npm
- MesloLGS NF fonts are downloaded directly into `~/Library/Fonts` and SHA256-verified (`install/fonts.sh`)
- Includes Ghostty, Zed, and VS Code Insiders casks (skip with `SKIP_MACOS_GUI_APPS=1`)
- Optional system defaults automation:
  ```bash
  APPLY_MACOS_DEFAULTS=1 ./bootstrap.sh
  ```
  Configures Finder (show extensions, path bar), Dock (autohide, smaller icons), keyboard (fast key repeat, press-and-hold disabled globally), screenshots (PNG to `~/Screenshots`), and more.

</details>

<details>
<summary><strong>💠 Windows (PowerShell 7+)</strong></summary>

Parallel bootstrap flow using `winget` and PowerShell modules:

- Installs tools via winget (idempotent — safe to re-run)
- Links dotfiles with symlinks/junctions; falls back to managed copies when restricted
- Managed copies tracked via `.dotfiles-managed` sidecar markers
- Configures Starship prompt, PSReadLine predictions, and module lazy-loading

</details>

## ⚙️ Configuration

GNU Stow and Python 3.8+ are required for Unix configuration changes. The default bootstrap installs these prerequisites. Omarchy provides Python and installs Stow through its package manager.

### Environment Variables

| Variable | Effect |
|----------|--------|
| `ONLY_STOW=1` | Skip package and runtime installers. Stow and post-stow configuration still run |
| `SKIP_<STEP>=1` | Skip a specific step (see full list below) |
| `APPLY_MACOS_DEFAULTS=1` | Opt-in to macOS system preferences |
| `DISABLE_MACOS_QUARANTINE=1` | Opt-in (with `APPLY_MACOS_DEFAULTS=1`): disable macOS download quarantine dialogs (`LSQuarantine`) |
| `EXTRA_TOOLS="pkg1 pkg2"` | Additional apt or pacman packages to install |
| `EXTRA_CONFLICT_FILES="path1"` | Extra files to back up before stowing |
| `BREWFILE_PATH=/path` | Override the macOS Brewfile |
| `SKIP_MACOS_GUI_APPS=1` | Skip macOS GUI app casks (`ghostty`, `visual-studio-code@insiders`, `zed`) |
| `BREW_CLEANUP=1` | Remove unlisted Homebrew packages |
| `UPGRADE_PACKAGES=1` | Also upgrade already-installed apt, Homebrew, and winget packages |
| `GIT_FROM_PPA=1` | Ubuntu only: install Git from the [git-core PPA](https://launchpad.net/~git-core/+archive/ubuntu/ppa) |
| `DOTFILES_PROFILE=default\|omarchy` | Force the full profile or the Omarchy profile (auto-detected by default) |
| `OMARCHY_GROUPS="terminal development kubernetes ai azure"` | Select optional groups. All five are enabled by default. Use `""` for the core only |
| `OMARCHY_BLESH=1` | Omarchy: install ble.sh 0.4 (`blesh-git`) from the AUR (bash autosuggestions + syntax highlighting) |
| `OMARCHY_DEV_ENVS="go bun"` | Omarchy development runtimes. Existing global mise versions are respected. Use `""` for none |
| `OMARCHY_AI_CLIS="claude codex copilot"` | Omarchy: AI coding CLIs installed with `omarchy install ai cli` (`""` for none) |
| `AUTO_INSTALL_STOW=0` | Disable automatic `stow` installation when `stow` is missing during stow step |
| `DOTFILES_MISE_MODE=shims\|activate` | Default `shims` (0 ms shell startup); set `activate` to run full `mise activate` for automatic per-directory `[env]` hooks |
| `SSH_THEME_ENABLED=0` | Disable temporary OSC 10/11/12 terminal tinting during interactive `ssh` sessions (`SSH_THEME_FOREGROUND`, `SSH_THEME_BACKGROUND`, `SSH_THEME_CURSOR` override `#RRGGBB` colors) |

<details>
<summary><strong>All SKIP flags</strong></summary>

**Linux/macOS** (`SKIP_<STEP>=1`):
`MACOS` · `PACKAGES` · `GIT_PPA` · `GH` · `SSH` · `OHMYZSH` · `FONTS` · `MISE` · `BUN` · `RELEASE_TOOLS` · `TMUX` · `NEOVIM` · `EZA` · `UV` · `AZURE_CLI` · `AI_TOOLS` · `RUST` · `WSL` · `MACOS_DEFAULTS` · `STOW` · `GIT_CONFIG` · `GIT_SIGNING` · `GIT_CREDENTIALS` · `SHELL`

Omarchy profile: `OMARCHY` · `GH` · `RUST` · `AZURE_CLI` · `STOW` · `GIT_CONFIG` · `OMARCHY_CONFIG`

Individual release tools: `SKIP_<TOOL>=1`, e.g. `SKIP_LAZYGIT`, `SKIP_FZF` (see `RELEASE_TOOLS` in `install/lib/releases.sh`).

**Windows** (`SKIP_<STEP>=1`):
`PACKAGES` · `GIT_TOOLS` · `NVM` · `AI_TOOLS` · `RUST` · `FONTS` · `EXTRAS` · `PROFILE` · `LINK` (or `STOW`)

</details>

### Shared agent instructions

Bootstrap sets up [shared writing instructions](ai/.agents/instructions.md) for Codex, Claude Code, GitHub Copilot CLI, Antigravity, and OpenCode on all supported platforms.
Agents use `unslop` for all prose, including replies and progress updates.
They also use `technical-writing` for documentation, pull request descriptions, and commit messages.

The default Unix profile uses the `ai` Stow package. Omarchy links the same file through its overlay.

On Omarchy, keep your local instructions in `~/.agents/AGENTS.md`.
The shared instructions ask agents to read that file at the start of each session.
Bootstrap backs up existing agent links to that file and restores them on uninstall.
You can edit your local instructions without rerunning bootstrap.

Windows links each agent to the shared file. If Windows blocks symlinks, bootstrap creates managed copies. Rerun `bootstrap.ps1` after you edit the shared instructions to refresh those copies.

Install both skills separately in each environment where you run agents. The commands require `npx`.

```bash
npx skills add cursor/plugins -g --skill unslop technical-writing
```

To update both skills, run this command.

```bash
npx skills update -g unslop technical-writing
```

Start a new session after a skill update. You do not need to rerun bootstrap. In Copilot CLI, run `/instructions` to check that it found `~/.copilot/copilot-instructions.md`. The repository's `.github/copilot-instructions.md` still applies to this project.

T3 Code stores Antigravity profiles separately. For each profile you want to use, link its `config/AGENTS.md` to `~/.agents/instructions.md` once. The profile directories live under `~/.t3/userdata/providers/antigravity/`.

### Git Identity

Identity, signing key, and delta settings live in one file shared by every profile, `~/.config/git/dotfiles.gitconfig`; the default profile's `~/.gitconfig` includes it and adds its editor, ignore file, and aliases. The shared file includes `~/.gitconfig.local` for machine-specific overrides (not tracked). Bootstrap auto-configures:

- **1Password SSH signing** — if `op-ssh-sign` is detected, enables `gpg.format=ssh` commit signing (`SKIP_GIT_SIGNING=1` to disable)
- **GitHub credential helper** — if `gh` CLI is detected, sets it as the HTTPS credential helper (`SKIP_GIT_CREDENTIALS=1` to disable)

```ini
# ~/.gitconfig.local — add your own overrides here
[user]
    name = Your Name
    email = you@example.com
```

### Adding New Config Modules

```bash
mkdir -p alacritty && cp ~/.config/alacritty/alacritty.toml alacritty/.config/alacritty/alacritty.toml
# Add "alacritty" to STOW_DIRS in bootstrap.sh, then:
stow -v -R -t "$HOME" -d "$(pwd)" alacritty
```

## 🔑 Aliases & Key Bindings

<details>
<summary><strong>File Navigation (eza)</strong></summary>

| Alias | Command |
|-------|---------|
| `ls` | `eza` |
| `ll` | `eza -alF --icons` (detailed list) |
| `la` | `eza -a --icons` (show hidden) |
| `lt` | `eza --tree --level=2 --icons` (tree view) |

</details>

<details>
<summary><strong>Git shortcuts</strong></summary>

| Alias | Command |
|-------|---------|
| `g` | `git` |
| `gs` | `git status` |
| `ga` | `git add` |
| `gc` / `gcm` | `git commit` / `git commit -m` |
| `gd` | `git diff` (rendered by delta with side-by-side view) |
| `gco` | `git checkout` |
| `gb` | `git branch` |
| `gl` | `git log` (pretty graph format) |
| `gp` | `git pull` |
| `lg` | `lazygit` |

</details>

<details>
<summary><strong>Tools & Navigation</strong></summary>

| Alias | Command |
|-------|---------|
| `v` / `vim` | `nvim` (Neovim with LazyVim) |
| `y` | `yazi` (changes directory on exit) |
| `cat` | `bat` (syntax-highlighted output) |
| `z <path>` | `zoxide` (smart directory jump) |
| `zi` | Interactive directory picker |
| `fp` | Fuzzy find files with bat preview |
| `fe` | Fuzzy find environment variables |
| `t` / `ta` / `tn` | tmux / attach / new session |
| `c` | `clear` |
| `..` / `...` | `cd ..` / `cd ../..` |
| `k` | `kubectl` (if installed) |
| `py` | `python3` |
| `code-p` / `code-w` | VS Code Insiders (profile switching) |

</details>

<details>
<summary><strong>Key bindings</strong></summary>

| Binding | Action |
|---------|--------|
| `Ctrl+R` | Shell history search (Atuin) |
| `Ctrl+T` | Fuzzy file finder (fzf / PSFzf) |
| `Ctrl+A` | Tmux prefix (replaces `Ctrl+B`) |
| `Prefix + r` | Reload tmux config |

</details>

## 🔒 Security

All third-party downloads are **SHA256-verified** — if a checksum doesn't match, the installer fails immediately. Distro packages are authenticated by apt or pacman. No silent fallbacks.

Pinned versions and checksums live in `install/versions.env` (Bash) and `install/versions.ps1` (PowerShell). Refresh with:

```bash
bash scripts/bump-versions.sh       # Refresh Bash and PowerShell pins
bash scripts/check-version-pins.sh  # Validate required pins and file parity
```

The Bash updater runs on Ubuntu, Arch Linux, and macOS. The standalone
`scripts/bump-versions.ps1` command can re-sync `versions.ps1` from an existing
`versions.env` without downloading release assets again.

For better reliability with GitHub-hosted releases, you can optionally export
`GITHUB_TOKEN` (or `GH_TOKEN`) before running the updater. The script uses it
for GitHub API requests to reduce rate-limit failures. It also now falls back to
the newest compatible release when an upstream project's latest release is
missing required assets.

```bash
export GITHUB_TOKEN=your_github_token
bash scripts/bump-versions.sh
```

If you already use the GitHub CLI, a safer option is to reuse its stored token
instead of copying one into your shell history:

```bash
export GITHUB_TOKEN="$(gh auth token)"
bash scripts/bump-versions.sh
```

<details>
<summary><strong>Full checksum inventory</strong></summary>

| Env var | Secures |
|---------|---------|
| `<TOOL>_VERSION` + `<TOOL>_SHA256_{x86_64,arm64}` | Pinned release assets listed in `install/lib/releases.sh`: just, lazygit, fzf, zoxide, delta, bat, fd, hyperfine, glow, fastfetch, atuin, yazi, superfile, herdr, mise, Neovim (tmux uses `TMUX_SHA256_any` for its source tarball) |
| `NODE_VERSION` / `GO_VERSION` | Runtimes installed by mise, which verifies their upstream checksums |
| `RUSTUP_INSTALLER_SHA256` / `UV_INSTALLER_SHA256` / `BUN_INSTALLER_SHA256` / `HOMEBREW_INSTALLER_SHA256` / `AZURE_CLI_APT_INSTALLER_SHA256` | Installer scripts |
| `GH_APT_KEYRING_SHA256` | GitHub CLI apt repository keyring |
| `MESLO_*_TTF_SHA256` | MesloLGS NF fonts (4 variants) |
| `EZA_KEY_FINGERPRINT` | eza apt repo GPG key |
| `GIT_CORE_PPA_KEY_FINGERPRINT` | git-core PPA GPG key (opt-in) |
| `HOMEBREW_INSTALL_REF` / `ZSH_*_REF` / `POWERLEVEL10K*_REF` | Pinned git commits |

</details>

## 🧪 CI / Continuous Integration

Every push and PR is validated automatically:

| Workflow | What it checks |
|----------|---------------|
| **[Lint](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml)** | ShellCheck · PSScriptAnalyzer · version-pin validation · cross-platform CLI parity |
| **[Bootstrap](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml)** | Full bootstrap on Ubuntu 24.04 and 26.04, Arch Linux, macOS, and Windows · Tool verification · Symlink checks · Idempotency (runs twice) · Omarchy profile in a simulated home |
| **[Bump Versions](https://github.com/kariha70/dotfiles/actions/workflows/bump-versions.yml)** | Weekly automated PR refreshing `install/versions.env` and `install/versions.ps1` |

## 📁 Project Structure

```
dotfiles/
├── justfile                        # Maintenance recipes (lint, test, restow, bump)
├── bootstrap.sh                    # 🐧🍎  Linux / macOS entry point
├── bootstrap.ps1                   # 💠    Windows entry point
│
├── ai/                             # Shared writing instructions for coding agents
├── bash/                           # Bash config (stowed → ~/)
│   ├── .bashrc
│   ├── .bash_aliases               # Default-profile aliases (bash + zsh)
│   └── .config/
│       ├── atuin/config.toml       # Shared Atuin settings (also linked into omarchy/ and Windows)
│       ├── ripgreprc               # Shared ripgrep defaults (via RIPGREP_CONFIG_PATH)
│       └── shell/
│           ├── common.sh           # Interactive layer shared by bash + zsh (PATH, hooks, completions, local.sh)
│           ├── aliases-common.sh   # Non-conflicting aliases shared with omarchy/
│           ├── functions.sh        # y, extract, web search, caching (shared with omarchy/)
│           ├── ssh-theme.sh        # Interactive SSH OSC tint wrapper (shared with omarchy/)
│           ├── homebrew.sh         # Static Homebrew PATH/fpath setup (bash + zsh)
│           └── mise-activate.sh    # mise runtime activation (bash + zsh)
│
├── zsh/                            # Zsh config (stowed → ~/)
│   ├── .zshrc                      # Standalone Zsh: Powerlevel10k, plugins, audited compinit
│   └── .zlogin
│
├── git/                            # Git config (stowed → ~/)
│   ├── .gitconfig                  # Includes dotfiles.gitconfig; editor, ignore file, aliases
│   ├── .config/git/
│   │   └── dotfiles.gitconfig      # Identity, signing key, delta (shared with omarchy/)
│   └── .gitignore_global
│
├── vim/                            # Vim config (stowed → ~/)
│   └── .vimrc
│
├── nvim/                           # Neovim config (stowed → ~/.config/nvim)
│   └── .config/nvim/
│       ├── init.lua                # LazyVim entry point
│       ├── lazy-lock.json          # Locked plugin versions
│       └── lua/plugins/            # Custom plugin specs
│
├── omarchy/                        # Omarchy profile overlays (stowed → ~/ on Omarchy only)
│   └── .config/
│       ├── atuin/config.toml       # → bash/.config/atuin/config.toml
│       ├── ripgreprc               # → bash/.config/ripgreprc
│       ├── shell/
│       │   ├── blesh.sh            # Optional ble.sh and Starship integration
│       │   ├── personal.sh         # Personal bash layer, sourced from Omarchy's ~/.bashrc
│       │   ├── aliases-common.sh   # → bash/.config/shell/aliases-common.sh
│       │   ├── functions.sh        # → bash/.config/shell/functions.sh
│       │   └── ssh-theme.sh        # → bash/.config/shell/ssh-theme.sh
│       ├── starship/dotfiles.toml  # One-line starship prompt (via STARSHIP_CONFIG)
│       └── git/
│           ├── dotfiles.gitconfig  # → git/.config/git/dotfiles.gitconfig, included from Omarchy's git config
│           └── ignore              # → git/.gitignore_global
│
├── tmux/                           # Tmux config (stowed → ~/)
│   └── .tmux.conf                  # Ctrl+A prefix, mouse, renumber
│
├── windows/                        # Windows-only configs (linked by bootstrap.ps1)
│   ├── powershell/
│   │   └── Microsoft.PowerShell_profile.ps1
│   └── starship.toml
│
├── install/                        # Modular installers
│   ├── lib/
│   │   ├── helpers.sh              # Bash: platform detection, downloads, install_release
│   │   ├── releases.sh             # Pinned release assets (URLs + pin names)
│   │   └── helpers.ps1             # PowerShell: winget wrapper, link helpers
│   ├── versions.env                # Pinned versions + SHA256 checksums
│   ├── versions.ps1                # PowerShell version definitions
│   ├── Brewfile                    # macOS Homebrew manifest
│   ├── npm-globals.txt             # Global npm CLIs installed via mise
│   ├── macos.sh / macos-defaults.sh
│   ├── packages.sh                 # Base apt/pacman packages
│   ├── release-tools.sh            # Pinned CLI releases (just, lazygit, fzf, bat, ...)
│   ├── ohmyzsh.sh / fonts.sh
│   ├── gh.sh / git-ppa.sh / eza.sh / tmux.sh / neovim.sh
│   ├── mise.sh / bun.sh / rust.sh / uv.sh / ai-tools.sh
│   ├── azure-cli.sh / ssh.sh / wsl.sh
│   ├── git-config.sh / default-shell.sh
│   ├── omarchy.sh / omarchy-config.sh  # Omarchy profile: extras + hooking overlays in
│   └── *.ps1                       # Windows equivalents (winget-based)
│
├── scripts/
│   ├── bump-versions.sh            # Update versions + checksums
│   ├── bump-versions.ps1           # Sync PS versions from env
│   ├── check-version-pins.sh       # Validate pins (CI)
│   ├── check-tool-parity.sh        # Cross-platform tool list check (CI)
│   ├── check-installed-versions.sh # Installed tools match pins (CI)
│   ├── import-npm-globals.sh       # Copy nvm globals into npm-globals.txt
│   ├── arch-smoke-test.sh          # Arch bootstrap + idempotency test
│   ├── test-default-profile.sh     # Default profile in a simulated home
│   └── test-omarchy-profile.sh     # Omarchy profile in a simulated home
│
├── .github/
│   ├── workflows/
│   │   ├── lint.yml                # ShellCheck + PSScriptAnalyzer
│   │   └── bootstrap.yml           # Cross-platform smoke tests
│   ├── copilot-instructions.md     # GitHub Copilot context
│   └── PSScriptAnalyzerSettings.psd1
│
├── .shellcheckrc
├── AGENTS.md                       # AI assistant / contributor guidelines
└── LICENSE
```

## 🤝 Contributing

See [`AGENTS.md`](AGENTS.md) for repo conventions, coding style, and testing expectations. See [`.github/copilot-instructions.md`](.github/copilot-instructions.md) for GitHub Copilot context.

**Key points:**
- All shell scripts use `set -e` and `set -o pipefail`
- All installers hard-source `install/lib/helpers.sh` — never inline platform detection
- Run `shellcheck install/*.sh install/lib/helpers.sh` before committing
- Test changes on both a fresh install and a re-run (idempotency)
- Commit style: `feat:`, `fix:`, `chore:`, `docs:` (imperative mood)

## 📝 Post-Install Notes

- **Powerlevel10k** — the config wizard runs on first Zsh launch; if not, run `p10k configure`
- **Node.js / Go** — the pinned versions are global defaults; pin a project with `mise use node@22` (writes `mise.toml`). Global npm CLIs are mise tools that survive Node.js changes: list extra ones in `install/npm-globals.txt` (shared across machines) instead of running `npm install -g`. Migrating from nvm: run `scripts/import-npm-globals.sh` once per machine to copy existing globals into that list, then remove `~/.nvm`
- **Rust** — restart your shell, then verify with `rustc --version`
- **Remote SSH** — install **MesloLGS NF** on your *local* machine for proper icon rendering

---

<div align="center">
<sub>Built with 🔧 GNU Stow · ⚡ PowerShell · 🧪 GitHub Actions</sub>
</div>
