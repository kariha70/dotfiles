# shellcheck shell=bash
# Personal aliases shared by every profile (bash, zsh, and Omarchy).
#
# Sourced by ~/.config/shell/common.sh (default profile) and
# ~/.config/shell/personal.sh (Omarchy profile, via the symlink
# omarchy/.config/shell/aliases-common.sh). Never define names Omarchy owns
# (ls, lt, cd, g, ga, gd, gcm, gcam, gcad, t, c, n, ff, .., ...); those live
# in bash/.bash_aliases for the default profile only.

# Listing (Omarchy defines ls/lsa/lt/lta; these add ll/la/l everywhere)
if command -v eza &>/dev/null; then
    alias ll='eza -lah --group-directories-first --icons=auto'
    alias la='eza -a --group-directories-first --icons=auto'
    alias l='eza -F --group-directories-first --icons=auto'
else
    alias ll='ls -alFh'
    alias la='ls -A'
    alias l='ls -CF'
fi

# bat (Ubuntu packages may install it as batcat)
_dotfiles_bat=""
if command -v bat &>/dev/null; then
    _dotfiles_bat="bat"
elif command -v batcat &>/dev/null; then
    _dotfiles_bat="batcat"
fi

if [[ -n $_dotfiles_bat ]]; then
    # shellcheck disable=SC2139 # expand resolved bat binary at definition time
    alias cat="$_dotfiles_bat"
fi

if command -v fzf &>/dev/null; then
    alias fe='printenv | fzf'
    if [[ -n $_dotfiles_bat ]]; then
        # shellcheck disable=SC2139 # expand resolved bat binary at definition time
        alias fp="fzf --preview '$_dotfiles_bat --style=numbers --color=always --line-range :500 {}'"
    else
        alias fp="fzf --preview 'cat {}'"
    fi
fi
unset _dotfiles_bat

command -v lazygit &>/dev/null && alias lg='lazygit'
alias py='python3'

if command -v nvim &>/dev/null; then
    alias v='nvim'
    alias vim='nvim'
fi

alias mkdir='mkdir -p'
alias grep='grep --color=auto'

# tmux (Omarchy's t attaches to or creates the "Work" session)
if command -v tmux &>/dev/null; then
    alias ta='tmux attach -t'
    alias tn='tmux new -s'
fi

# Git (Omarchy provides g, gcm, gcam, gcad, and the ga/gd worktree functions)
alias gs='git status'
alias gc='git commit'
alias gco='git checkout'
alias gb='git branch'
alias gp='git pull'
alias gl='git log --graph --pretty=format:"%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset" --abbrev-commit'

if command -v code-insiders &>/dev/null; then
    alias code-p='code-insiders --user-data-dir ~/.code-data/kariha70'
    alias code-w='code-insiders --user-data-dir ~/.code-data/michag'
fi
