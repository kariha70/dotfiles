@{
    PACKAGES = @(
        @{ Id = 'Git.Git'; Name = 'Git' }
        @{ Id = 'GoLang.Go'; Name = 'Go' }
        @{ Id = 'Neovim.Neovim'; Name = 'Neovim' }
        @{ Id = 'Casey.Just'; Name = 'just' }
        @{ Id = 'GitHub.cli'; Name = 'GitHub CLI'; Optional = $true }
        @{ Id = 'Microsoft.AzureCLI'; Name = 'Azure CLI'; Optional = $true }
        @{ Id = '7zip.7zip'; Name = '7-Zip'; Optional = $true }
        @{ Id = 'GnuPG.GnuPG'; Name = 'GnuPG'; Optional = $true }
        @{ Id = 'jqlang.jq'; Name = 'jq'; Optional = $true }
        @{ Id = 'junegunn.fzf'; Name = 'fzf'; Optional = $true }
        @{ Id = 'BurntSushi.ripgrep.MSVC'; Name = 'ripgrep'; Optional = $true }
        @{ Id = 'sharkdp.fd'; Name = 'fd'; Optional = $true }
        @{ Id = 'sharkdp.bat'; Name = 'bat'; Optional = $true }
        @{ Id = 'ducaale.xh'; Name = 'xh'; Optional = $true }
        @{ Id = 'sharkdp.hyperfine'; Name = 'hyperfine'; Optional = $true }
        @{ Id = 'dalance.procs'; Name = 'procs'; Optional = $true }
        @{ Id = 'koalaman.shellcheck'; Name = 'ShellCheck'; Optional = $true }
        @{ Id = 'Miller.Miller'; Name = 'Miller (mlr)'; Optional = $true }
        @{ Id = 'Microsoft.VisualStudioCode.Insiders'; Name = 'VS Code Insiders'; Optional = $true }
    )
    GIT_TOOLS = @(
        @{ Id = 'ajeetdsouza.zoxide'; Name = 'zoxide' }
        @{ Id = 'JesseDuffield.lazygit'; Name = 'lazygit' }
        @{ Id = 'astral-sh.uv'; Name = 'uv' }
        @{ Id = 'Starship.Starship'; Name = 'Starship' }
        @{ Id = 'eza-community.eza'; Name = 'eza'; Optional = $true }
        @{ Id = 'dandavison.delta'; Name = 'git-delta'; Optional = $true }
    )
    NVM = @(@{ Id = 'CoreyButler.NVMforWindows'; Name = 'nvm-windows' })
    AI_TOOLS = @(
        @{ Id = 'OpenAI.Codex'; Name = 'Codex CLI' }
        @{ Id = 'Anthropic.ClaudeCode'; Name = 'Claude Code' }
        @{ Id = 'GitHub.Copilot'; Name = 'GitHub Copilot CLI' }
        @{ Id = 'EarendilWorks.pi'; Name = 'Pi Coding Agent' }
    )
    RUST = @(@{ Id = 'Rustlang.Rustup'; Name = 'rustup' })
    EXTRAS = @(
        @{ Id = 'charmbracelet.glow'; Name = 'Glow'; Optional = $true }
        @{ Id = 'Atuinsh.Atuin'; Name = 'Atuin'; Optional = $true }
        @{ Id = 'Fastfetch-cli.Fastfetch'; Name = 'Fastfetch'; Optional = $true }
        @{ Id = 'sxyazi.yazi'; Name = 'Yazi'; Optional = $true }
        @{ Id = 'yorukot.superfile'; Name = 'superfile'; Optional = $true }
        @{ Id = 'aristocratos.btop4win'; Name = 'btop'; Optional = $true }
        @{ Id = 'Clement.bottom'; Name = 'bottom'; Optional = $true }
        @{ Id = 'bootandy.dust'; Name = 'dust'; Optional = $true }
        @{ Id = 'orf.gping'; Name = 'gping'; Optional = $true }
        @{ Id = 'HTTPie.HTTPie'; Name = 'HTTPie'; Optional = $true }
        @{ Id = 'dbrgn.tealdeer'; Name = 'tealdeer (tldr)'; Optional = $true }
        @{ Id = 'direnv.direnv'; Name = 'direnv'; Optional = $true }
        @{ Id = 'FiloSottile.age'; Name = 'age'; Optional = $true }
        @{ Id = 'muesli.duf'; Name = 'duf'; Optional = $true }
        @{ Id = 'Helm.Helm'; Name = 'helm'; Optional = $true }
        @{ Id = 'Kubernetes.kubectl'; Name = 'kubectl'; Optional = $true }
    )
    # Standalone only. Bootstrap uses nvm-windows.
    BUN = @(@{ Id = 'Oven-sh.Bun'; Name = 'bun' })
}
