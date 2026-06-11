# Use a separate target dir from terminal so we don't fight Claude Code's cargo
alias cargot='CARGO_TARGET_DIR=target/term cargo'
alias cs='claude-squad'
alias lclaude='ANTHROPIC_BASE_URL=http://localhost:11434 ANTHROPIC_AUTH_TOKEN=ollama ANTHROPIC_MODEL=qwen3-coder:30b ANTHROPIC_SMALL_FAST_MODEL=qwen3-coder:30b claude'
alias l='ls -lah' ll='ls -lh' la='ls -lAh'
alias md='mkdir -p'
alias grep='grep --color=auto'
