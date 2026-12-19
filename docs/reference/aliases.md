# Aliases and key bindings

Unix aliases are split between two files:

- `bash/.config/shell/aliases-common.sh` holds non-conflicting aliases shared by Bash, Zsh, and Omarchy.
- `bash/.bash_aliases` holds default-profile aliases whose names Omarchy defines itself (`ls`, `lt`, `t`, `g`, `ga`, `gcm`, `gd`, `c`, `..`, `...`).

Windows mirrors the cross-platform subset as PowerShell functions and aliases in `windows/powershell/Microsoft.PowerShell_profile.ps1`.

## File navigation (`eza`)

| Alias | Unix command | Windows command | Notes |
|-------|--------------|-----------------|-------|
| `ls` | `eza` | `eza` | Default Unix profile and Windows (Omarchy keeps its own `ls`) |
| `ll` | `eza -lah --group-directories-first --icons=auto` | `eza -al --icons --git` | Falls back to `ls -alFh` on Unix without `eza` |
| `la` | `eza -a --group-directories-first --icons=auto` | `eza -a --icons` | Falls back to `ls -A` on Unix without `eza` |
| `l` | `eza -F --group-directories-first --icons=auto` | Not defined | Unix only; falls back to `ls -CF` without `eza` |
| `lt` | `eza --tree --level=2 --icons` | `eza --tree --level=2 --icons` | Default Unix profile and Windows (Omarchy keeps its own `lt`) |

## Git shortcuts

| Alias | Command | Platforms |
|-------|---------|-----------|
| `g` | `git` | Default Unix profile, Windows (Omarchy defines its own `g`) |
| `gs` | `git status` | All |
| `ga` | `git add` | Default Unix profile, Windows (Omarchy defines its own `ga` worktree function) |
| `gc` | `git commit` | All |
| `gcm` | `git commit -m` | Default Unix profile, Windows (Omarchy defines its own `gcm`) |
| `gd` | `git diff` (paged through delta with side-by-side view) | Default Unix profile, Windows (Omarchy defines its own `gd` worktree function) |
| `gco` | `git checkout` | All |
| `gb` | `git branch` | All |
| `gl` | Pretty graph `git log` | All |
| `gp` | `git pull` | All |
| `lg` | `lazygit` | All |

## Tools and navigation

| Alias or function | Command | Platforms | Description |
|-------------------|---------|-----------|-------------|
| `v`, `vim` | `nvim` | All | Neovim with LazyVim |
| `y` | `yazi` wrapper | All | Changes the shell working directory to Yazi's last directory on exit |
| `cat` | `bat` (or `batcat`) | All | Syntax-highlighted file viewer |
| `z <path>` | `zoxide` | All | Directory jump |
| `zi` | `zoxide` interactive | All | Interactive directory picker |
| `fp` | `fzf` with `bat` preview | Unix | Fuzzy find files with preview |
| `fe` | `printenv \| fzf` | Unix | Fuzzy find environment variables |
| `t`, `ta`, `tn` | `tmux`, `tmux attach -t`, `tmux new -s` | Unix | `ta` and `tn` on all Unix profiles; `t` on default profile only (Omarchy owns `t`) |
| `c` | `clear` | Default Unix profile | Clear terminal (Omarchy owns `c`) |
| `..`, `...` | `cd ..`, `cd ../..` | Default Unix profile, Windows | Move up one or two directories |
| `k` | `kubectl` | All | Kubernetes CLI (defined when `kubectl` is installed on Unix) |
| `py` | `python3` | Unix | Python shortcut |
| `mkdir` | `mkdir -p` | Unix | Create parent directories automatically |
| `grep` | `grep --color=auto` | Unix | Colorized grep output |
| `extract <archive>` | Archive helper function | Unix | Extracts common tar, zip, gz, bz2, xz, zst, 7z, and rar archives |
| `google`, `ddg`, `web_search` | Browser search helper | Unix | Opens a search query in the default browser |
| `code-p`, `code-w` | `code-insiders --user-data-dir ...` | All | VS Code Insiders profile launchers (`~/.code-data/kariha70` and `~/.code-data/michag`) |

## Key bindings

| Binding | Action |
|---------|--------|
| `Ctrl+R` | Shell history search ([Atuin](https://github.com/atuinsh/atuin)) |
| `Ctrl+T` | Fuzzy file finder ([fzf](https://github.com/junegunn/fzf) on Unix, PSFzf on Windows) |
| `Ctrl+A` | tmux prefix (replaces default `Ctrl+B`) |
| `Prefix + r` | Reload `~/.tmux.conf` |
| `Prefix + \|` | Split tmux pane horizontally in the current directory |
| `Prefix + -` | Split tmux pane vertically in the current directory |
| `Prefix + H`, `J`, `K`, `L` | Resize tmux pane by 5 cells (repeatable) |
| `Prefix + S` | Toggle `synchronize-panes` |

## tmux defaults

`tmux/.tmux.conf` configures these defaults:

| Setting | Value |
|---------|-------|
| **Prefix** | `Ctrl+A` |
| **Mouse** | Enabled |
| **Window and pane numbering** | Starts at `1` (`base-index 1`, `pane-base-index 1`) |
| **Renumber on close** | Enabled (`renumber-windows on`) |
| **Copy and status keys** | `vi` (`mode-keys vi`, `status-keys vi`) |
| **History limit** | `10000` lines |
| **Passthrough** | Disabled (`allow-passthrough off`) to prevent raw OSC leaks into prompts |
| **Escape time** | `10 ms` locally, `50 ms` over SSH |
