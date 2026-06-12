# Spec 2 — Ghostty terminal config

**Status:** design, ready for plan
**Profile scope:** `desktop` only (Ghostty is a GUI terminal; never on servers/containers)
**Recommended order:** after Spec 1 (theme) — Ghostty reuses the Catppuccin palette.
**Platforms:** macOS (primary) + Linux. **Not** Windows.

## Problem

No terminal emulator is managed, so the foundation of the whole UI — the 16 ANSI
colors, bg/fg, font, padding — is default/random per machine. Spec 1 themes every
*downstream* tool; this spec manages the *source* palette and the font that renders
the Nerd Font glyphs eza/starship/tmux already emit (otherwise: tofu boxes).

## Decision

Add a chezmoi-managed `dot_config/ghostty/config` (Ghostty's single INI-style file).
Catppuccin Mocha theme, JetBrains Mono Nerd Font. Ghostty silently ignores keys for
other platforms, so a **single non-template file** works for macOS + Linux.

### Config contents

```ini
theme = catppuccin-mocha                 # built-in; ties to Spec 1 ANSI foundation
font-family = "JetBrainsMono Nerd Font"
font-size = 13                           # tune to taste
font-feature = calt, liga               # ligatures on

window-padding-x = 8
window-padding-y = 6
window-padding-balance = true
mouse-hide-while-typing = true
cursor-style = block
cursor-style-blink = false

shell-integration = zsh
shell-integration-features = cursor,sudo,title

# macOS-only keys (ignored elsewhere)
macos-option-as-alt = true              # make Alt-keybindings work
macos-titlebar-style = transparent
```

Background opacity/blur left opaque by default (taste; note as an easy later tweak).

## Division of labor with tmux

- **Ghostty owns:** window, font, theme/palette, padding, OS-level window shortcuts.
- **tmux owns:** sessions, windows, panes, copy-mode — everything *inside*.
- **Do NOT** bind splits/panes in Ghostty — they would collide with the tmux prefix
  workflow (`tmux.conf` already owns `h/j/k/l`, swap-window, etc.). Keep Ghostty
  keybindings minimal (clipboard/quick-terminal at most); rely on Ghostty defaults.

## chezmoi mechanics

- New file: `dot_config/ghostty/config` (plain, not `.tmpl`).
- **Application gate:** Ghostty is desktop-only. Add to `.chezmoiignore`:
  - always on Windows;
  - when `profile != "desktop"` (uses **Spec 3**'s `profile` var). If Spec 3 hasn't
    landed yet, OS-gating alone is harmless (servers won't have Ghostty installed),
    but prefer the profile gate once available.
- **Package install** (`run_once_before_10-install-packages.sh.tmpl`): add the
  `ghostty` cask to the macOS/desktop branch. Linux install is manual/optional — note
  it, don't block on it.

## Verification (sandbox HOME)

```sh
HOME="$SBX" chezmoi cat    --source="$PWD" "$SBX/.config/ghostty/config"   # renders
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/ghostty"          # idempotent
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config/ghostty"          # empty = ok
ghostty +show-config                                                       # if installed: validates syntax
```

GUI rendering (font glyphs, palette) is a manual human check — cannot be verified in
a headless sandbox. State that in the plan.

## Non-goals

- No tab/split keybindings (delegated to tmux).
- No Linux package automation (manual install documented).
- No theme-switching (Mocha baked, per Spec 1).
