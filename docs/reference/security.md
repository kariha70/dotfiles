# Security and integrity

Directly downloaded release assets, fonts, apt keyrings, and installer scripts are verified against repository-pinned SHA256 checksums. If a checksum is missing or does not match, the installer exits immediately with no fallback. Package-manager installs (`apt`, `pacman`, Homebrew, `winget`, and `mise`-managed npm CLIs, which install `latest` without repository SHA256 pins) rely on their respective package managers' integrity checks.

## Version pinning

Pinned versions and checksums are centralized in two files:

| File | Platform | Format |
|------|----------|--------|
| `install/versions.env` | Linux and macOS (Bash) | Shell variable assignments |
| `install/versions.ps1` | Windows (PowerShell) | PowerShell ordered hashtable |

### Refreshing pins

Run `scripts/bump-versions.sh` to download new releases, compute SHA256 hashes, and update both pin files:

```bash
bash scripts/bump-versions.sh
bash scripts/check-version-pins.sh
```

::: warning
Commit both `install/versions.env` and `install/versions.ps1` together so Linux, macOS, and Windows stay in sync.
:::

The Bash updater runs on Ubuntu, Arch Linux, and macOS. To re-sync `install/versions.ps1` from an existing `install/versions.env` without downloading assets again, run `pwsh -File scripts/bump-versions.ps1`.

Export `GITHUB_TOKEN` (or `GH_TOKEN`) before running `scripts/bump-versions.sh` to avoid GitHub API rate limits:

```bash
export GITHUB_TOKEN="$(gh auth token)"
bash scripts/bump-versions.sh
```

## Checksum inventory

Each directly downloaded asset is checked against a pinned variable:

| Environment variable | Secures |
|----------------------|---------|
| `<TOOL>_VERSION` and `<TOOL>_SHA256_{x86_64,arm64}` | Pinned release assets in `install/lib/releases.sh`: `just`, `lazygit`, `fzf`, `zoxide`, `delta`, `bat`, `fd`, `hyperfine`, `glow`, `fastfetch`, `atuin`, `yazi`, `superfile`, `herdr`, `mise`, and `neovim` (`tmux` uses `TMUX_SHA256_any` for its source tarball) |
| `HERDR_WINDOWS_PREVIEW_TAG`, `HERDR_WINDOWS_ASSET`, `HERDR_WINDOWS_BINARY_SHA256_x86_64` | Windows Herdr preview build installed by `install/ai-tools.ps1` |
| `NODE_VERSION`, `GO_VERSION` | Runtimes installed by `mise`, which verifies upstream checksums |
| `RUSTUP_INSTALLER_SHA256`, `UV_INSTALLER_SHA256`, `BUN_INSTALLER_SHA256`, `HOMEBREW_INSTALLER_SHA256`, `AZURE_CLI_APT_INSTALLER_SHA256` | Upstream installer scripts |
| `GH_APT_KEYRING_SHA256` | GitHub CLI apt repository keyring |
| `MESLO_*_TTF_SHA256` | Four MesloLGS NF font files (`Regular`, `Bold`, `Italic`, `Bold Italic`) |

## GPG key verification

- The `eza` apt repository signing key is checked against `EZA_KEY_FINGERPRINT`. If the fingerprint does not match, `install/eza.sh` exits before adding the repository.
- The GitHub CLI apt repository keyring is verified against `GH_APT_KEYRING_SHA256`.
- The opt-in git-core PPA (`GIT_FROM_PPA=1`) signing key is checked against `GIT_CORE_PPA_KEY_FINGERPRINT`, which `scripts/bump-versions.sh` cross-checks between Launchpad and the Ubuntu keyserver.

## Upgrades on rerun

Pinned installers compare the installed version against the pinned version on every run. A missing or older binary is replaced with the pinned release, while a newer user-managed binary is left alone. Bumping a pin and rerunning `./bootstrap.sh` upgrades existing machines. On Windows, `install/ai-tools.ps1` writes the installed Herdr preview tag next to `herdr.exe` so reruns upgrade when `HERDR_WINDOWS_PREVIEW_TAG` changes.

## Pinned Git commits

Repositories cloned or fetched by installers are pinned to exact commit SHAs instead of branch tips:

| Variable | Repository |
|----------|------------|
| `HOMEBREW_INSTALL_REF` | [Homebrew/install](https://github.com/Homebrew/install) |
| `ZSH_AUTOSUGGESTIONS_REF` | [zsh-users/zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) |
| `ZSH_SYNTAX_HIGHLIGHTING_REF` | [zsh-users/zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting) |
| `POWERLEVEL10K_REF` | [romkatv/powerlevel10k](https://github.com/romkatv/powerlevel10k) |
| `POWERLEVEL10K_MEDIA_REF` | [romkatv/powerlevel10k-media](https://github.com/romkatv/powerlevel10k-media) (MesloLGS NF font files) |

::: info
`scripts/bump-versions.sh` updates pinned commit SHAs alongside the SHA256 checksums so a single pull request refreshes all pins together.
:::

## CI validation

Four GitHub Actions workflows validate and maintain the repository:

| Workflow | Trigger | What it checks |
|----------|---------|----------------|
| [Lint](https://github.com/kariha70/dotfiles/actions/workflows/lint.yml) | Push and pull request to `main` | [ShellCheck](https://www.shellcheck.net/), [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer), version-pin validation, and cross-platform CLI parity |
| [Bootstrap](https://github.com/kariha70/dotfiles/actions/workflows/bootstrap.yml) | Push and pull request to `main` | Full bootstrap, tool and symlink checks, relocation and profile tests, and a second idempotency run on Ubuntu 24.04, Ubuntu 26.04, Arch Linux, and macOS. On Windows, runs `test-agent-instructions.ps1`, a smoke run of `bootstrap.ps1` with installer and link steps skipped, and PowerShell syntax checks |
| [Bump Versions](https://github.com/kariha70/dotfiles/actions/workflows/bump-versions.yml) | Weekly schedule and manual dispatch | Refreshes `install/versions.env` and `install/versions.ps1`, opens or updates a pull request, and runs `Lint` and `Bootstrap` against the commit |
| [Deploy Docs](https://github.com/kariha70/dotfiles/actions/workflows/pages.yml) | Push to `main` touching `docs/` or `package*.json` | Builds the VitePress site with `npm run docs:build` and publishes to GitHub Pages |
