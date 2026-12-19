---
layout: home
hero:
  name: "Dotfiles"
  text: "One command. Any platform."
  tagline: "Cross-platform dotfiles with idempotent bootstrap, SHA256-verified downloads, and CI checks."
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: View on GitHub
      link: https://github.com/kariha70/dotfiles
features:
  - title: Cross-platform bootstrap
    details: Supports Ubuntu, Arch Linux, Omarchy, macOS, WSL, and Windows using apt, pacman, Homebrew, and winget.
  - title: 30+ CLI tools
    details: Installs and configures eza, bat, ripgrep, fd, delta, lazygit, yazi, atuin, zoxide, fzf, Neovim, tmux, and AI coding CLIs.
  - title: SHA256-verified downloads
    details: Directly downloaded release assets, fonts, apt keyrings, and installer scripts are checked against pinned SHA256 digests and fail closed on mismatch.
  - title: Tested in CI on every push
    details: GitHub Actions runs ShellCheck, PSScriptAnalyzer, pin and parity checks, Unix bootstrap tests (Ubuntu 24.04 and 26.04, Arch Linux, macOS), and Windows smoke, syntax, and agent-link tests.
  - title: Fast shell startup
    details: Uses mise shims by default, mtime-cached tool init and completions, standalone Zsh plugins, and idle-deferred PowerShell modules.
  - title: GNU Stow and modular installers
    details: Manages 7 default Stow packages, an Omarchy overlay package, and independent re-runnable installer scripts.
---
