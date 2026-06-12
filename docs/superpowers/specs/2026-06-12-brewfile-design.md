# Declarative packages (Brewfile) — Design

Owner: LBQT. Status: approved 2026-06-12. Worktree-isolated refactor of the chezmoi
dotfiles repo bootstrap.

Replace the hardcoded `brew install …` line in the bootstrap with a versioned
`Brewfile` driven by `brew bundle`, so the full macOS toolset (formulae, casks,
fonts) lives in one declarative, diffable file. Optionally codify a small set of
macOS `defaults` tweaks.

## Conflict surface

Touches `run_once_before_10-install-packages.sh.tmpl` and adds a `Brewfile`.
**Conflicts with the modern-CLI spec (C)** — both change what the bootstrap
installs. Sequence: **land C first, then D folds C's new tools (eza/bat/atuin/
fzf-tab) into the Brewfile**; or land D first and C adds its tools to the Brewfile
instead of the inline list. Either order works as long as they are not parallel.
Parallel-safe with nvim, tmux, CI, git.

## Decisions (locked)

1. **Scope: macOS/Homebrew only.** The Linux/apt branch of the bootstrap stays as an
   inline package list — `brew bundle` is Homebrew-specific and there is no clean
   apt equivalent worth building. The Brewfile replaces only the darwin branch.
2. **`Brewfile` at repo root**, applied by the existing
   `run_once_before_10-install-packages.sh.tmpl` darwin branch via
   `brew bundle --file=<chezmoi source>/Brewfile`. Because run_once scripts execute
   with the source available, reference it through `{{ .chezmoi.sourceDir }}/Brewfile`
   in the template, or `chezmoi cat`-style. **Decision:** template the Brewfile path
   from `.chezmoi.sourceDir` so it resolves on any machine.
3. **Brewfile contents** = current bootstrap formulae + the Nerd Font cask the CLI
   spec needs:
   ```ruby
   brew "starship"
   brew "fzf"
   brew "zoxide"
   brew "ripgrep"
   brew "fd"
   brew "direnv"
   brew "tmux"
   brew "neovim"
   brew "zsh-autosuggestions"
   brew "zsh-syntax-highlighting"
   brew "zsh-completions"
   brew "chezmoi"
   cask "1password-cli"        # or brew "1password-cli" depending on tap
   cask "font-jetbrains-mono-nerd-font"
   ```
   (eza/bat/atuin/git-delta get appended by whichever of specs C/B lands — keep this
   file the single source of truth and remove those tools from any inline list.)
4. **macOS `defaults` (optional, behind a flag):** a separate
   `run_once_after_30-macos-defaults.sh.tmpl`, darwin-only, with a *short* curated
   set (faster key repeat, show hidden files in Finder, no press-and-hold). Gated
   behind a `promptBoolOnce` `macosDefaults` (default false) so it never surprises a
   work machine. **This is optional** — implementer may ship the Brewfile alone and
   leave defaults for a follow-up.
5. **`brew bundle cleanup` is NOT run** automatically — it would uninstall anything
   not in the Brewfile (and we saw how brew autoremove cascades, e.g. openjdk@17).
   Document `brew bundle cleanup --file=…` as a manual, opt-in command.

## File changes

- New `Brewfile` (repo root). Add to `.chezmoiignore` so it is not applied to `~`
  (it is build input, like `docs/`).
- `run_once_before_10-install-packages.sh.tmpl`: darwin branch → ensure brew, then
  `brew bundle --file="{{ .chezmoi.sourceDir }}/Brewfile"`. Linux branch unchanged.
- (optional) `run_once_after_30-macos-defaults.sh.tmpl` + `macosDefaults` prompt in
  `.chezmoi.toml.tmpl`.
- README: document the Brewfile as the macOS package source and the manual cleanup
  command.

## Acceptance criteria

- [ ] Fresh darwin bootstrap installs every formula/cask via `brew bundle` with no
      inline `brew install` line remaining.
- [ ] `Brewfile` is ignored by chezmoi (not written into `~`).
- [ ] Re-running the bootstrap is a no-op when everything is already installed.
- [ ] Linux apt path is unchanged and still works (CI spec covers this).
- [ ] No automatic `brew bundle cleanup` runs.
- [ ] (if defaults shipped) `macosDefaults=false` renders/runs nothing.

## Out of scope

apt/winget Brewfile equivalents, `mas` App Store apps, full macOS defaults catalog,
uninstall/cleanup automation, per-machine Brewfile variants (use chezmoi templating
later if a work machine needs a different set).
