# shellcheck shell=sh
# ~/.config/shell/aliases.sh — 跨平台公共别名（macOS zsh + Linux bash 兼容）
# 个人或单机私有别名请写到 ~/.config/shell/local.sh（不进 Git）。

alias ..='cd ..'
alias ...='cd ../..'
alias -- -='cd -'
alias grep='grep --color=auto'
alias diff='diff --color=auto'
alias mkdir='mkdir -pv'
alias cp='cp -i'
alias mv='mv -i'
alias path='printf "%s\n" "$PATH" | tr ":" "\n"'

if [ "$(uname -s)" = "Linux" ]; then
  alias rm='rm -I'
  command -v ip >/dev/null 2>&1 && alias ip='ip -color=auto'
else
  alias screenoff='pmset displaysleepnow'
fi

if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto --group-directories-first'
  alias l='eza -lah --icons=auto --group-directories-first --git'
  alias ll='eza -lah --header --icons=auto --group-directories-first --git'
  alias la='eza -a --icons=auto --group-directories-first'
  alias lt='eza --tree --level=2 --icons=auto --group-directories-first'
else
  alias l='ls -lah'
  alias ll='ls -alF'
  alias la='ls -A'
fi

if command -v bat >/dev/null 2>&1; then
  alias cat='bat'
  alias catp='bat --paging=never --style=plain'
  alias catn='bat --paging=never --style=numbers'
fi

command -v rg >/dev/null 2>&1 && alias rgrep='rg'
command -v btop >/dev/null 2>&1 && alias top='btop'
command -v duf >/dev/null 2>&1 && alias df='duf'
command -v dust >/dev/null 2>&1 && alias dud='dust'
command -v delta >/dev/null 2>&1 && alias gd='git diff'
command -v nvim >/dev/null 2>&1 && alias vim='nvim' && alias vi='nvim'
command -v kubectl >/dev/null 2>&1 && alias k='kubectl'
