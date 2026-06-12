# Declarative macOS package manifest — single source of truth for `brew bundle`.
# Applied by run_once_before_10-install-packages.sh.tmpl (darwin branch).
# The Linux/apt path stays inline in that script; brew bundle is Homebrew-only.
#
# NOTE: `brew bundle cleanup` is intentionally NOT run by the bootstrap — it would
# uninstall anything missing here and cascade autoremoves. To prune manually:
#   brew bundle cleanup --file=<chezmoi source>/Brewfile

# prompt / shell
brew "starship"
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "zsh-completions"
brew "fzf-tab"

# navigation / search
brew "fzf"
brew "zoxide"
brew "ripgrep"
brew "fd"
brew "eza"
brew "bat"

# environment / multiplexing / editor
brew "direnv"
brew "tmux"
brew "neovim"

# git / history
brew "git-delta"
brew "atuin"
brew "lazygit"
brew "gh"

# nvim toolchain (LSP/treesitter prerequisites: node, rust, parser CLI)
brew "node"
brew "rustup"
brew "tree-sitter"

# secrets
cask "1password-cli"

# JDK for the nvim java language server (jdtls); temurin puts `java` on PATH
cask "temurin"

# fonts (Nerd Font for starship/eza/fzf-tab glyphs + nvim icons)
cask "font-jetbrains-mono-nerd-font"

# desktop apps (GUI; macOS-only — Linux install is manual, see docs)
cask "ghostty"
