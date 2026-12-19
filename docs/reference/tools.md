# Tools and runtimes

Bootstrap installs 30+ CLI tools, language runtimes, and shell integrations across Linux, macOS, and Windows.

## CLI tools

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

Herdr detects Codex CLI, Claude Code, and GitHub Copilot CLI automatically. To enable session restoration and lifecycle reporting, install its optional integrations:

```bash
herdr integration install codex
herdr integration install claude
herdr integration install copilot
```

::: info Linux package behavior
Ubuntu uses apt for stable base packages and SHA256-verified, pinned upstream releases for fast-moving tools (`fzf`, `bat`, `fd`, `hyperfine`, `tmux`, `just`, `delta`, `zoxide`, `lazygit`, `glow`, `fastfetch`, `atuin`, `yazi`, `superfile`, `herdr`, `mise`, and `Neovim`). `gh` comes from GitHub's official apt repository, and Git can come from the git-core PPA when `GIT_FROM_PPA=1` is set. Arch Linux uses signed packages from the official pacman repositories when available. Optional packages such as `procs` are skipped when the distro does not provide them.
:::

## Development runtimes

| Runtime | Linux and macOS | Windows |
|---------|-----------------|---------|
| **Node.js** | [mise](https://mise.jdx.dev/) (pinned global default, per-project via `mise.toml`) | [nvm-windows](https://github.com/coreybutler/nvm-windows) via winget |
| **Bun** | Official installer or Homebrew | Standalone `install/bun.ps1` via winget (not invoked by `bootstrap.ps1`) |
| **Go** | [mise](https://mise.jdx.dev/) (pinned global default, per-project via `mise.toml`) | winget |
| **Rust** | [rustup](https://rustup.rs/) with stable toolchain | rustup via winget |
| **Python** | [uv](https://github.com/astral-sh/uv) | winget |

## Shell experience

| Area | Linux and macOS (default profile) | Windows |
|------|-----------------------------------|---------|
| **Shell** | Standalone Zsh (direct plugins, no Oh My Zsh runtime) | PowerShell 7+ |
| **Prompt** | Powerlevel10k | Starship |
| **History** | Atuin (synced and searchable) | Atuin and PSReadLine |
| **Completions** | Audited `compinit`, Homebrew `site-functions`, mtime-cached `kubectl`, `helm`, and `gh` | PSFzf and Terminal-Icons |
| **Plugins and helpers** | `zsh-autosuggestions`, `zsh-syntax-highlighting`, cached `fzf` init, Git aliases, `extract`, and `web_search` | PSFzf and Terminal-Icons |
| **Runtime loading** | mise shims (0 ms startup; set `DOTFILES_MISE_MODE=activate` for full activation) | Modules deferred to first idle |

On Omarchy, bootstrap keeps Bash with Starship and layers personal helpers on top. See [Platform details](../guide/platforms.md#omarchy).
