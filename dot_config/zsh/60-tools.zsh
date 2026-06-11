command -v fzf    >/dev/null && source <(fzf --zsh)
command -v zoxide >/dev/null && eval "$(zoxide init zsh)"
command -v direnv >/dev/null && eval "$(direnv hook zsh)"
# atuin LAST so its Ctrl-R + Up-arrow bindings win over fzf's Ctrl-R.
command -v atuin  >/dev/null && eval "$(atuin init zsh)"
# bat: man pager + theme. cat stays native. batcat covers Debian/Ubuntu.
BAT=$(command -v bat 2>/dev/null || command -v batcat 2>/dev/null)
if [[ -n $BAT ]]; then
  export MANPAGER="sh -c 'col -bx | $BAT -l man -p'" MANROFFOPT="-c"
  export BAT_THEME="${BAT_THEME:-ansi}"   # overridable in 90-local.zsh
fi
