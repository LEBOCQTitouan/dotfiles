<!--
  MAINTENANCE: this is the ONE place in this repo that can drift from reality.
  Update it in the SAME commit as any tmux bind change (see tmux.conf / utility.conf).
  Keep it tiny — only the custom binds, not tmux defaults. Prefix is C-b.
-->

# tmux cheatsheet

Prefix = `C-b`. Custom binds only — defaults still apply.

## Panes
- `prefix h` / `j` / `k` / `l` — focus pane left / down / up / right (repeatable)
- `prefix e` — kill all *other* panes in the window

## Windows
- `C-S-Left` / `C-S-Right` — swap window left / right and follow it

## Tools & toggles
- `prefix g` — lazygit popup (in the pane's cwd)
- `prefix m` — toggle mouse mode
- `prefix r` — reload tmux config
- `prefix ?` — this cheatsheet

## Copy mode (vi)
- `v` — begin selection
- `y` — yank selection to the system clipboard

---
Aliases & shell functions: run `keys`. Everything: run `cheat`.
