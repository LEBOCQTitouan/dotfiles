# Use a separate target dir from terminal so we don't fight Claude Code's cargo
alias cargot='CARGO_TARGET_DIR=target/term cargo'
alias cs='claude-squad'
alias lclaude='ANTHROPIC_BASE_URL=http://localhost:11434 ANTHROPIC_AUTH_TOKEN=ollama ANTHROPIC_MODEL=qwen3-coder:30b ANTHROPIC_SMALL_FAST_MODEL=qwen3-coder:30b claude'
# eza: modern ls with icons + git status. Falls back to plain ls if absent.
if command -v eza >/dev/null; then
  alias ls='eza --group-directories-first --icons=auto'
  alias l='eza -lah --git --group-directories-first --icons=auto'
  alias ll='eza -lh --git --group-directories-first --icons=auto'
  alias la='eza -lAh --git --group-directories-first --icons=auto'
  alias lt='eza --tree --level=2 --group-directories-first --icons=auto'
else
  alias l='ls -lah' ll='ls -lh' la='ls -lAh'
fi
alias md='mkdir -p'
alias grep='grep --color=auto'
