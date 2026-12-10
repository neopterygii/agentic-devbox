# ~/.bashrc: copied from the image on first start, then yours to edit.

# Before the interactive guard: non-interactive shells (agent tools, `ssh box cmd`)
# still need the locale and ~/.local/bin, where Claude Code and your tools live.
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

# Not interactive? Stop here.
case $- in *i*) ;; *) return ;; esac

HISTCONTROL=ignoreboth
HISTSIZE=10000
HISTFILESIZE=20000
shopt -s histappend checkwinsize

alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias ls='ls --color=auto'
alias grep='grep --color=auto'

[ -f /usr/share/bash-completion/bash_completion ] && . /usr/share/bash-completion/bash_completion
# Ctrl-R fuzzy history search, Ctrl-T fuzzy file picker.
[ -f /usr/share/doc/fzf/examples/key-bindings.bash ] && . /usr/share/doc/fzf/examples/key-bindings.bash

# Prompt: user@host:dir (git branch)
__git_branch() { git branch --show-current 2>/dev/null | sed 's/.*/ (&)/'; }
PS1='\[\e[1;32m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0;33m\]$(__git_branch)\[\e[0m\]\$ '

# Your additions go below, or in ~/.bash_aliases.
[ -f "$HOME/.bash_aliases" ] && . "$HOME/.bash_aliases"
