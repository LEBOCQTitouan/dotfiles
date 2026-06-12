# tmux modernize — Design

Owner: LBQT. Status: approved 2026-06-12. Worktree-isolated upgrade to the
chezmoi dotfiles repo.

Modernize the hand-rolled tmux config: add a plugin manager and session
persistence, fix the terminal/RGB and Esc-latency settings, drop the deprecated
macOS clipboard shim, and add the copy-mode and indexing ergonomics power users
expect — without losing the existing custom blue statusline.

## Conflict surface

Touches **only** `dot_config/tmux/**` and the bootstrap package list addition for
`tpm` (Homebrew `tmux-plugin-manager` is not packaged — tpm installs via git, see
below). Parallel-safe with the nvim, CI, git, CLI, and Brewfile specs.

## Current state (audited)

- `tmux.conf` + `macos.conf` + `statusline.conf` + `utility.conf`, sourced from
  `tmux.conf`. macOS guarded via `if-shell "uname -s | grep -q Darwin"`.
- `default-terminal "xterm-256color"` + `terminal-overrides ",xterm-256color:Tc"`.
- `mouse on`, `focus-events on`, `mode-keys vi`, hjkl pane nav, `C-S-Left/Right`
  window swap, `prefix r` reload, `prefix e` kill-other-panes, `prefix g` lazygit
  popup, `prefix m` mouse toggle. Prefix is the default `C-b`.
- `macos.conf` uses `reattach-to-user-namespace` for clipboard.
- Custom statusline in `statusline.conf` (blue `#005DFF`/`#181C38` theme).

## Decisions (locked)

1. **Plugin manager: TPM** via `run_once`-cloned `~/.config/tmux/plugins/tpm`
   (Homebrew has no tpm formula). Plugins: `tmux-plugins/tpm`,
   `tmux-plugins/tmux-sensible`, `tmux-plugins/tmux-resurrect`,
   `tmux-plugins/tmux-continuum`. Auto-install on first launch via the standard
   tpm bootstrap block so a fresh machine self-provisions.
2. **Terminal:** `default-terminal "tmux-256color"` + `terminal-overrides ",*256col*:Tc"`
   for truecolor. Replaces the xterm-256color half-step.
3. **Esc latency:** `set -sg escape-time 10` explicit (don't rely on the tmux 3.5
   default) — fixes nvim insert-mode lag.
4. **Clipboard:** remove `reattach-to-user-namespace` from `macos.conf`. Modern
   tmux uses native pbcopy/pasteboard; set `set -g set-clipboard on` and a
   copy-mode-vi `y` binding (`copy-pipe-and-cancel pbcopy` on darwin, `wl-copy`/
   `xclip` on linux via the OS guard). Keep `macos.conf` only for the undercurl
   overrides, which are still valid.
5. **Ergonomics:** `base-index 1`, `pane-base-index 1`, `renumber-windows on`,
   `history-limit 50000`, copy-mode-vi `v` begin-selection + `y` yank, keep all
   existing keybinds. Prefix stays `C-b` (no remap — user did not ask; low value,
   high muscle-memory cost). Document the remap as an easy local tweak instead.
6. **continuum:** `@continuum-restore on`, save interval default (15 min). resurrect
   captures pane contents (`@resurrect-capture-pane-contents on`).

## File changes

- `dot_config/tmux/tmux.conf`: terminal, escape-time, base-index, history-limit,
  set-clipboard; append the TPM plugin list + `run '~/.config/tmux/plugins/tpm/tpm'`
  as the LAST line (after sourcing the sub-configs).
- `dot_config/tmux/macos.conf`: drop reattach-to-user-namespace `default-command`;
  keep undercurl overrides.
- `dot_config/tmux/utility.conf`: add copy-mode-vi `v`/`y` bindings (OS-guarded
  clipboard command). Rename to `.tmpl` if templating the clipboard cmd, OR keep
  `if-shell` guards in-file (prefer in-file `if-shell` to stay non-templated, matching
  the existing macOS guard pattern).
- `statusline.conf`: unchanged.
- New `run_once_before_15-install-tpm.sh.tmpl`: clone tpm if absent
  (`git clone https://github.com/tmux-plugins/tpm ~/.config/tmux/plugins/tpm`),
  non-Windows only.

## Acceptance criteria

- [ ] Fresh `tmux` launch auto-installs plugins (tpm bootstrap) with no manual step.
- [ ] `tmux display-message -p '#{escape-time}'` → `10`.
- [ ] Truecolor verified inside tmux (`tmux info | grep Tc`, or a 24-bit color test).
- [ ] Yank in copy-mode (`prefix [`, select, `y`) lands text in the system clipboard
      on macOS.
- [ ] Windows/panes index from 1; closing a window renumbers.
- [ ] Session survives `tmux kill-server` + restart (resurrect/continuum restore).
- [ ] Existing keybinds (hjkl nav, lazygit popup, reload, mouse toggle) still work.
- [ ] No `reattach-to-user-namespace` reference remains; statusline visually unchanged.
- [ ] `chezmoi apply` idempotent.

## Out of scope

Prefix remap, vim-tmux-navigator cross-pane nvim integration (revisit with the nvim
spec), catppuccin/theme swap, tmux-fzf, status-line rewrite.
