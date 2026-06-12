#!/bin/sh
# headless-bootstrap.sh — drop a sane ~/.bashrc into a throwaway container.
# Usage: curl -fsSL <raw-url>/scripts/headless-bootstrap.sh | sh
# No installs, no git clone. Idempotent: re-running appends nothing new.
set -eu

MARKER="# >>> headless-bootstrap >>>"
RC="${HOME}/.bashrc"

if [ -f "$RC" ] && grep -qF "$MARKER" "$RC"; then
  echo "headless-bootstrap: already present in $RC — nothing to do."
  exit 0
fi

cat >> "$RC" <<'EOF'
# >>> headless-bootstrap >>>
case $- in *i*) ;; *) return ;; esac
HISTSIZE=10000; HISTFILESIZE=20000; HISTCONTROL=ignoreboth
shopt -s histappend checkwinsize 2>/dev/null || true
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --group-directories-first --icons=auto'
  alias l='eza -lah --git --icons=auto'; alias ll='eza -lh --git --icons=auto'
else
  alias l='ls -lah'; alias ll='ls -lh'; alias la='ls -lAh'
fi
alias md='mkdir -p'; alias grep='grep --color=auto'; alias ..='cd ..'
command -v fzf    >/dev/null 2>&1 && eval "$(fzf --bash)" 2>/dev/null || true
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
else
  PS1='\[\e[32m\]\u@\h\[\e[0m\]:\[\e[34m\]\w\[\e[0m\]\$ '
fi
# <<< headless-bootstrap <<<
EOF

echo "headless-bootstrap: wrote shell setup to $RC. Open a new shell or 'source $RC'."
