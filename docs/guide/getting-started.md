# Getting started

Bootstrap a machine with one command on Linux, macOS, WSL, or Windows.

## Prerequisites

- **Linux and macOS**: `git` to clone the repository. Configuration steps also require Python 3.8+ and GNU Stow, which the default bootstrap installs automatically (Omarchy ships Python and installs Stow through its package manager).
- **Windows**: `git`, PowerShell 7+ (`pwsh`), and `winget`.

::: tip HTTPS clone works without SSH keys
The clone URL uses HTTPS so it works on fresh machines before SSH keys are configured.
:::

## Linux, macOS, and WSL

```bash
git clone https://github.com/kariha70/dotfiles.git ~/dotfiles
cd ~/dotfiles && ./bootstrap.sh
```

## Windows (PowerShell 7+)

```powershell
git clone https://github.com/kariha70/dotfiles.git $HOME\dotfiles
Set-Location $HOME\dotfiles
pwsh -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\bootstrap.ps1
```

Restart your shell to load the new configuration.

## What bootstrap does

The bootstrap scripts are idempotent and safe to rerun. On a default run, bootstrap performs these steps:

- Installs 30+ CLI tools (`eza`, `ripgrep`, `bat`, `fzf`, `lazygit`, `delta`, and others listed in [Tools and runtimes](../reference/tools.md)).
- Installs development runtimes (Node.js and Go through `mise`, Rust through `rustup`, Python through `uv`, and Bun on Unix).
- Installs standalone Zsh plugins and Powerlevel10k and sets Zsh as the default login shell on the default Linux and macOS profile. On [Omarchy](./platforms.md#omarchy), bootstrap keeps Bash with Starship and layers personal settings on top.
- Configures PowerShell 7 with Starship and PSReadLine on Windows.
- Symlinks dotfiles into `$HOME` with GNU Stow on Unix, or with PowerShell symlinks, junctions, or managed copies on Windows.
- Installs MesloLGS NF fonts for terminal icons (skipped on WSL and Omarchy).
- Configures Git with `delta`, 1Password SSH commit signing when detected, and the `gh` credential helper when detected.
- Links shared writing instructions (`ai/.agents/instructions.md`) for supported coding agents.
- Verifies directly downloaded release assets, fonts, apt keyrings, and installer scripts against repository-pinned SHA256 checksums and stops if any checksum fails. Distro packages, Homebrew, `winget`, and `mise`-managed npm CLIs rely on their package managers' integrity checks.

## Post-install notes

::: warning First-launch tasks
A few tools need one extra step after bootstrap finishes.
:::

| Tool | Action |
|------|--------|
| **Powerlevel10k** | The configuration wizard runs on first Zsh launch. Run `p10k configure` if you want to trigger it manually. |
| **Node.js and Go** | Pinned versions are installed as global `mise` defaults. Pin a project with `mise use node@22`, which writes `mise.toml`. |
| **Global npm CLIs** | Add packages to `install/npm-globals.txt` instead of running `npm install -g`. `mise` installs them across machines and preserves them across Node.js upgrades. When migrating from `nvm`, run `scripts/import-npm-globals.sh` once per machine. |
| **Rust** | Restart your shell, then verify with `rustc --version`. |
| **Remote SSH** | Install MesloLGS NF on your local machine so icons render over SSH. |
| **Agent skills** | Install the `unslop` and `technical-writing` skills separately with `npx skills add cursor/plugins -g --skill unslop technical-writing`. See [Shared agent instructions](./configuration.md#shared-agent-instructions). |
