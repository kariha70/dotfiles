# Disable Powerlevel10k instant prompt in tmux sessions to avoid raw OSC escape
# sequences (e.g., background probes) leaking into the prompt. Keep it enabled
# elsewhere for faster startup.
if [[ -n "$TMUX" ]]; then
  export POWERLEVEL9K_INSTANT_PROMPT=off
fi

# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ "${POWERLEVEL9K_INSTANT_PROMPT:-}" != off && -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# .zshrc — standalone Zsh setup (direct Powerlevel10k + plugins, no Oh My Zsh runtime)

# Deduplicate PATH and FPATH entries across nested shells and tmux panes.
typeset -U path fpath

# Load Homebrew environment early (zero subprocesses) so Homebrew binaries
# win over macOS system tools and site-functions are on fpath before compinit.
if [[ -f "$HOME/.config/shell/homebrew.sh" ]]; then
  . "$HOME/.config/shell/homebrew.sh"
fi

# --- Shell options & history -------------------------------------------------

HISTFILE="${HISTFILE:-$HOME/.zsh_history}"
HISTSIZE=50000
SAVEHIST=10000

setopt auto_cd auto_pushd pushd_ignore_dups pushd_minus
setopt extended_history hist_expire_dups_first hist_ignore_dups hist_ignore_space hist_verify share_history
setopt auto_menu complete_in_word always_to_end interactive_comments
unsetopt menu_complete flow_control

# --- Key bindings ------------------------------------------------------------

bindkey -e
bindkey '^[[H' beginning-of-line        # Home
bindkey '^[[F' end-of-line              # End
bindkey '^[OH' beginning-of-line        # Home (application mode)
bindkey '^[OF' end-of-line              # End (application mode)
bindkey '^[[3~' delete-char             # Delete
bindkey '^[[1;5C' forward-word          # Ctrl+Right
bindkey '^[[1;5D' backward-word         # Ctrl+Left
bindkey '^[[1;3C' forward-word          # Option+Right
bindkey '^[[1;3D' backward-word         # Option+Left
bindkey '^[[Z' reverse-menu-complete    # Shift+Tab
bindkey '^U' backward-kill-line         # Ctrl+U

# --- Completion (daily compaudit, cached bytecode dump) ----------------------

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"
[[ -n ${LS_COLORS-} ]] && zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

_dotfiles_zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump-${ZSH_VERSION}"
[[ -d "${_dotfiles_zcompdump:h}" ]] || mkdir -p "${_dotfiles_zcompdump:h}"
autoload -Uz compinit
# Re-run full compinit -i (including compaudit security checks) once per day;
# reuse the compiled dump with -C in between.
_dotfiles_zcompdump_fresh=( "$_dotfiles_zcompdump"(Nmh-24) )
if (( ${#_dotfiles_zcompdump_fresh} )); then
  compinit -C -d "$_dotfiles_zcompdump"
else
  compinit -i -d "$_dotfiles_zcompdump"
  if [[ -s "$_dotfiles_zcompdump" && ( ! -s "${_dotfiles_zcompdump}.zwc" || "$_dotfiles_zcompdump" -nt "${_dotfiles_zcompdump}.zwc" ) ]]; then
    zcompile "$_dotfiles_zcompdump" 2>/dev/null || true
  fi
fi
unset _dotfiles_zcompdump _dotfiles_zcompdump_fresh

# --- Theme & plugins ---------------------------------------------------------

# Locate standalone repos in ~/.local/share/zsh, falling back to legacy
# ~/.oh-my-zsh/custom so existing machines keep working before re-running bootstrap.
_dotfiles_zsh_source() {
  local rel="$1" base
  for base in "${ZSH_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/zsh}" "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"; do
    if [[ -r "$base/$rel" ]]; then
      source "$base/$rel"
      return 0
    fi
  done
}

_dotfiles_zsh_source "themes/powerlevel10k/powerlevel10k.zsh-theme"
# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

_dotfiles_zsh_source "plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"

# Everything zsh shares with bash: PATH, fzf, tool hooks, completions,
# aliases (~/.bash_aliases), and functions. Sourced after compinit so
# completions find _comps loaded.
if [[ -f "$HOME/.config/shell/common.sh" ]]; then
  . "$HOME/.config/shell/common.sh"
else
  echo "~/.zshrc: ~/.config/shell/common.sh is missing; run ONLY_STOW=1 ./bootstrap.sh in the dotfiles repo." >&2
fi

# Load zsh-syntax-highlighting last so it wraps ZLE widgets added by fzf and atuin.
_dotfiles_zsh_source "plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
unset -f _dotfiles_zsh_source
