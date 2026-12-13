# .bash_aliases — default-profile aliases (bash and zsh).
#
# Shared non-conflicting aliases live in ~/.config/shell/aliases-common.sh;
# this file holds only aliases that would overlap Omarchy's own definitions.

if command -v eza &>/dev/null; then
    alias ls='eza'
    alias lt='eza --tree --level=2 --icons'
fi

# fd alias (only when fd is installed as fdfind on Ubuntu)
if ! command -v fd &>/dev/null && command -v fdfind &>/dev/null; then
    alias fd='fdfind'
fi

# tmux
alias t='tmux'

# git
alias g='git'
alias ga='git add'
alias gcm='git commit -m'
alias gd='git diff'

# utils
alias c='clear'
alias ..='cd ..'
alias ...='cd ../..'
