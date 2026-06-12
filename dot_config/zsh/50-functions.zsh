# Shell functions. Add helpers here as real needs appear.

# keys — browse the *live* aliases and user functions through fzf, previewing
# each one's definition. Reads the running shell, so it never drifts from a doc:
# rename an alias and `keys` reflects it instantly. No fzf? Plain dump instead.
keys() {
  emulate -L zsh
  if ! command -v fzf >/dev/null 2>&1; then
    print -P '%F{yellow}keys: fzf not found — plain dump%f' >&2
    alias
    print -l -- ${(ok)functions:#_*}
    return 0
  fi
  local dir name sel
  dir=$(mktemp -d) || return 1
  {
    # One file per name holds its definition; fzf previews it with `cat`.
    for name in ${(k)functions}; do
      [[ $name == _* ]] && continue            # skip completion/internal helpers
      whence -f -- "$name" > "$dir/$name" 2>/dev/null
    done
    for name in ${(k)aliases}; do
      alias -- "$name" > "$dir/$name" 2>/dev/null
    done
    sel=$(print -l -- $dir/*(N:t) | sort -u | fzf \
            --prompt='keys> ' --height=80% --reverse \
            --preview="cat -- $dir/{}" --preview-window='right,60%') \
      && [[ -n $sel ]] && print -r -- "$sel"
  } always {
    rm -rf -- "$dir"
  }
}

# Alt-k: browse keys inline and drop the chosen name onto the command line.
if command -v fzf >/dev/null 2>&1; then
  _keys_widget() { local k; k=$(keys) && LBUFFER+="$k"; zle reset-prompt }
  zle -N _keys_widget
  bindkey '^[k' _keys_widget
fi

# cheat — single muscle-memory entry to every cheatsheet. fzf menu routes to the
# live alias/function browser, the tmux popup's source, or the nvim reminder.
cheat() {
  emulate -L zsh
  if ! command -v fzf >/dev/null 2>&1; then
    print -r -- "cheat: aliases/functions -> run 'keys' | tmux -> prefix ? | nvim -> <leader> (pause) or <leader>sk"
    return 0
  fi
  local choice f bat
  choice=$(print -l 'aliases & functions' 'tmux' 'nvim' \
             | fzf --prompt='cheat> ' --height=30% --reverse) || return 0
  case $choice in
    'aliases & functions') keys ;;
    tmux)
      f=~/.config/tmux/cheatsheet.md
      bat=$(command -v bat || command -v batcat)
      if [[ -n $bat ]]; then "$bat" --style=plain --color=always "$f"; else cat -- "$f"; fi
      ;;
    nvim)
      print -r -- "nvim: press <leader> and pause for which-key, or <leader>sk to search keymaps."
      ;;
  esac
}
