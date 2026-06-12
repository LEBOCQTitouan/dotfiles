# Spec 1 — Theme source of truth (Catppuccin Mocha)

**Status:** design, ready for plan
**Profile scope:** all profiles (theme is profile-agnostic)
**Recommended order:** do this FIRST — it recolors files Specs 2 & 3 build on.

## Problem

Every tool picks its own colors today, so there is no coherent visual identity and
no single foundation palette:

- Terminal emulator palette (the 16 ANSI colors + bg/fg) is **unmanaged** — bat
  (`BAT_THEME=ansi`) and eza inherit whatever the terminal happens to be.
- `dot_config/tmux/statusline.conf` is a hand-rolled **blue** palette
  (`#181C38 / #005DFF / #77ABFF`), unrelated to anything else.
- `dot_config/starship.toml` is explicitly "minimal, iterate as needed" — barely styled.
- fzf has **no** color options set (`FZF_DEFAULT_OPTS` unset) → default magenta/green.
- delta uses default colors; nvim uses LazyVim's default colorscheme.

## Decision

Adopt **Catppuccin Mocha** everywhere, **baked in** (no theme-switch data var —
YAGNI across heterogeneous config formats). Use each tool's first-party Catppuccin
integration so configs stay small. The terminal palette (set by Ghostty in Spec 2)
is the load-bearing foundation; everything else is tuned to match it even when run
under a non-Ghostty terminal.

### Palette reference (Mocha)

```
base    #1e1e2e   mantle  #181825   crust   #11111b
surface0#313244   surface1#45475a   surface2#585b70
text    #cdd6f4   subtext0#a6adc8   overlay0#6c7086
blue    #89b4fa   lavender#b4befe   sapphire#74c7ec
green   #a6e3a1   yellow  #f9e2af   peach   #fab387
red     #f38ba8   mauve   #cba6f7   teal    #94e2d5
```

## Per-tool plan

| Tool | Change | Mechanism |
| --- | --- | --- |
| **tmux statusline** | replace blue palette with Mocha hexes; keep the powerline structure | edit `dot_config/tmux/statusline.conf` (base→`#1e1e2e`, accent→`#89b4fa`, active-bg→`#45475a`, etc.) |
| **starship** | upgrade from minimal to themed; adopt official Catppuccin Mocha palette block + `palette = "catppuccin_mocha"` | edit `dot_config/starship.toml` |
| **fzf** | set `FZF_DEFAULT_OPTS` with the Mocha `--color` string (also styles fzf-tab) | add to `dot_config/zsh/60-tools.zsh` (or a new `65-theme.zsh`) |
| **bat** | keep `BAT_THEME=ansi` (inherits the Catppuccin ANSI palette from the terminal) — **recommended**, avoids the `bat cache --build` dance. Upgrade path noted below. | already in `60-tools.zsh`; no change unless upgrading |
| **delta** | add a Catppuccin Mocha `[delta]` feature block | edit `dot_gitconfig.tmpl` — **gate with Spec 3's `delta` bool** so ops boxes without delta are unaffected |
| **eza / LS_COLORS** | optional: Catppuccin `LS_COLORS` via `vivid` if present, else leave eza defaults (fine on a Mocha bg) | guarded line in zsh tools module; YAGNI-skip acceptable |
| **nvim** | add Catppuccin plugin spec, set Mocha as LazyVim colorscheme | new `dot_config/nvim/lua/plugins/catppuccin.lua` |

### bat upgrade path (deferred)

True Catppuccin bat theme needs the `.tmTheme` dropped into bat's config dir and a
`bat cache --build` (a `run_once_after`). Not worth it while `ansi` tracks the
terminal palette. Revisit only if bat output looks off under a non-Catppuccin terminal.

## Non-goals

- No runtime palette-injection plumbing (rejected: brittle across INI/TOML/Lua/zsh).
- No light (Latte) variant. No theme-switching.

## Cross-spec coupling

- The delta block edit must use the `delta` bool introduced in **Spec 3**. If Spec 3
  has not landed, gate on `{{ if ne .chezmoi.os "..." }}`-free presence instead and
  retrofit the bool later — but prefer landing Spec 3's data var first for this one line.
- Ghostty's `theme = catppuccin-mocha` (**Spec 2**) sets the ANSI foundation; until it
  lands, `bat=ansi`/eza reflect the current terminal, not Mocha. Acceptable interim.

## Verification (sandbox HOME)

```sh
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/tmux/statusline.conf"   # Mocha hexes
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/starship.toml"          # palette block
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config"                     # idempotent
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config"                     # empty = ok
```

Color correctness is a manual visual check (tmux statusline, prompt, `fzf`, `nvim`).
Document in the plan that visual confirmation is human-in-the-loop.
