# Shortcut discoverability — Design

Owner: LBQT. Status: approved 2026-06-12. Worktree-isolated upgrade to the chezmoi
dotfiles repo.

Make custom keybindings and aliases discoverable on demand so they stop being
forgotten. Guiding principle: **prefer live introspection over a hand-maintained
cheatsheet** — a static doc drifts the moment a binding changes and loses trust.
Each tool surfaces its *actual* current bindings.

## Conflict surface

Touches `dot_config/zsh/50-functions.zsh` (new `keys` function), `dot_config/tmux/**`
(popup bind + a small cheatsheet file), and the bootstrap (ensure `fzf`/`bat` present —
already installed). The nvim half (which-key `desc` labeling) is owned by the **nvim
spec**, not here. Sequence after the nvim and tmux specs so it builds on their binds.
Parallel-safe with CI, git, Brewfile.

## Components

### zsh — `keys` (live alias/function browser)

A function in `50-functions.zsh`:

- `keys` with no args → `fzf` over the live output of `alias` plus the names of
  user-defined `functions`, with a preview pane showing each one's definition
  (`alias <name>` / `whence -f <name>`). Always accurate because it reads the running
  shell, never a doc.
- Optional ZLE widget bound to a key (e.g. `^[k` / Alt-k? — pick a free chord; verify
  it doesn't collide with existing binds) to invoke it inline.
- Degrade gracefully if `fzf` is absent (plain `alias` dump).

### tmux — curated `prefix ?` popup

- Override the default `prefix ?` (noisy `list-keys`) with a `display-popup` that
  renders a short, curated `~/.config/tmux/cheatsheet.md` via `bat`
  (`bat --style=plain --color=always`), falling back to `cat`.
- The cheatsheet lists only the **custom** binds (hjkl nav, lazygit popup, reload,
  kill-others, window swap, mouse toggle, copy-mode yank, this help popup). This is
  the one place that can drift — keep it tiny and update it in the same commit as any
  tmux bind change. Document that rule in a comment at the top of the file.
- Decision (from chat): curated popup over `tmux-which-key` — fewer deps, no
  double-maintained menu.

### Unified entry — `cheat` (optional, recommended)

A tiny zsh function that is the single muscle-memory entry point:

- `cheat` → an `fzf` menu with three choices: **aliases/functions** (calls `keys`),
  **tmux** (opens the tmux cheatsheet via `bat`), **nvim** (prints the reminder:
  "press `<leader>` and pause, or `<leader>sk` to search keymaps").
- Keeps one command in the user's head instead of three.

## Decisions (locked)

1. Live introspection wherever possible (`keys` reads the shell, nvim which-key reads
   real maps); a static file only for tmux, kept minimal.
2. Curated tmux popup, not `tmux-which-key`.
3. nvim discoverability (which-key `desc` on all custom maps) is delivered by the nvim
   spec; this spec only documents the `cheat` → nvim pointer.
4. No new heavyweight deps — reuse `fzf` + `bat` already in the stack.

## Acceptance criteria

- [ ] `keys` opens an fzf list of current aliases + functions with working previews;
      falls back cleanly without fzf.
- [ ] `prefix ?` in tmux opens the curated popup; default noisy list-keys no longer bound there.
- [ ] `cheat` routes to all three surfaces.
- [ ] Renaming a shell alias is immediately reflected in `keys` (no doc edit needed).
- [ ] tmux cheatsheet file carries the "update in the same commit as bind changes" note.
- [ ] `chezmoi apply` idempotent.

## Out of scope

Auto-generating the tmux cheatsheet from `list-keys` parsing, a global keybinding
registry across tools, exporting cheatsheets to HTML/PDF, `tmux-which-key`, nvim
which-key config (nvim spec owns it).
