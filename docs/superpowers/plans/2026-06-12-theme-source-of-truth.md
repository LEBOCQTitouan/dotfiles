# Theme Source of Truth (Catppuccin Mocha) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bake Catppuccin Mocha into tmux statusline, starship, fzf, delta, and nvim so the toolchain shares one coherent palette (bat stays `ansi`).

**Architecture:** Each tool gets its first-party Catppuccin Mocha colors written directly into its chezmoi *source* config (no theme-switch data var — baked in, YAGNI). No new runtime plumbing. The delta block is recolored in place (not gated on a `delta` bool, because Spec 3 has **not** landed — see "Cross-spec coupling" below).

**Tech Stack:** chezmoi (source repo), tmux, starship (TOML), fzf (`FZF_DEFAULT_OPTS`), git-delta (gitconfig), Neovim/LazyVim (Lua).

---

## Mocha palette reference (used throughout)

```
base    #1e1e2e   mantle  #181825   crust   #11111b
surface0#313244   surface1#45475a   surface2#585b70
text    #cdd6f4   subtext0#a6adc8   overlay0#6c7086
blue    #89b4fa   lavender#b4befe   sapphire#74c7ec
green   #a6e3a1   yellow  #f9e2af   peach   #fab387
red     #f38ba8   mauve   #cba6f7   teal    #94e2d5
rosewater #f5e0dc
```

## Testability note (read before starting)

These are **declarative config files**, not executable code — there is nothing to unit-test with TDD. "Verification" for each task is two mechanical checks against a **sandbox HOME** (never the real `~`, per CLAUDE.md):

1. **Render check** — `chezmoi cat` shows the expected Mocha hexes.
2. **Idempotency** — after `chezmoi apply`, a second `apply` is a no-op AND `chezmoi status` prints nothing.

**Color correctness is a human-in-the-loop visual check** (does the tmux bar / prompt / `fzf` / `nvim` actually look right). The plan **cannot** assert that — flag it to the user at the end; do not claim colors are "verified."

### Sandbox bootstrap (run once at the start of execution)

```sh
SBX=$(mktemp -d); mkdir -p "$SBX/.config/chezmoi"
cat > "$SBX/.config/chezmoi/chezmoi.toml" <<'TOML'
[data]
    work = false
    email = "lebocq.tit@gmail.com"
    name = "titouanlebocq"
    sign = false
[onepassword]
    prompt = false
TOML
# Pre-create nvim dir so any run_once git-clone stays offline; copy real confs in
# (none of the files in this plan clone, but keep apply offline by habit).
export SBX
```

> `sign = false` keeps `dot_gitconfig.tmpl` rendering without prompting for a signing key.
> "config file template has changed" during apply is the benign hand-seeded-toml warning, not a pending change.

---

## Cross-spec coupling (decided, do not re-litigate)

- **Spec 3 (`delta` bool) has NOT landed.** `.chezmoi.toml.tmpl` has no `delta` var and `dot_gitconfig.tmpl`'s `[delta]` block is unconditional. Per the spec's fallback ("if Spec 3 has not landed … retrofit the bool later"), Task 4 recolors the **existing unconditional block in place**. Leave a `# TODO(Spec 3)` marker so the retrofit is a one-line wrap later.
- **Spec 2 (Ghostty `theme = catppuccin-mocha`)** sets the ANSI foundation. Until it lands, `bat=ansi`/eza reflect the current terminal, not Mocha. Acceptable interim — bat stays untouched in this plan.

---

## File Structure

| File | Action | Responsibility |
| --- | --- | --- |
| `dot_config/tmux/statusline.conf` | Modify | Recolor powerline statusline blue→Mocha |
| `dot_config/starship.toml` | Modify | Add Mocha palette block + `palette = "catppuccin_mocha"` |
| `dot_config/zsh/65-theme.zsh` | Create | `FZF_DEFAULT_OPTS` Mocha `--color` (also styles fzf-tab) |
| `dot_gitconfig.tmpl` | Modify | Recolor `[delta]` block to Mocha (in place) |
| `dot_config/nvim/lua/plugins/catppuccin.lua` | Create | Catppuccin plugin + LazyVim `colorscheme = "catppuccin-mocha"` |

bat (`BAT_THEME=ansi` in `dot_config/zsh/60-tools.zsh`) is intentionally **unchanged**.

---

## Task 1: Recolor tmux statusline

**Files:**
- Modify: `dot_config/tmux/statusline.conf` (whole file)

Color mapping applied (old blue → Mocha): `#181C38`→`#1e1e2e` (base), `#005DFF`→`#89b4fa` (blue), `#77ABFF`→`#b4befe` (lavender), `#394264`→`#45475a` (surface1), light fg on a colored bg → `#1e1e2e` (dark text on light accent, the Catppuccin convention). Powerline structure is preserved.

- [ ] **Step 1: Replace the file contents**

Replace the entire contents of `dot_config/tmux/statusline.conf` with:

```tmux
# status bar setup
set -g status "on"
set -g status-interval 1
set -g status-justify "left"
set -g status-bg "#1e1e2e"

set -g status-left-length "100"
set -g status-left-style NONE
set -g status-left "#[fg=#1e1e2e,bg=#89b4fa,bold] #S #[fg=#89b4fa,bg=#b4befe,nobold,nounderscore,noitalics]#[fg=#1e1e2e,bg=#b4befe,bold] #(whoami) #[fg=#b4befe,bg=#1e1e2e]"

set -g status-right-length "100"
set -g status-right-style NONE
set -g status-right "#[fg=#89b4fa,bg=#1e1e2e]#[fg=#89b4fa,bg=#1e1e2e,nobold,nounderscore,noitalics]#[fg=#1e1e2e,bg=#89b4fa,bold] #h "

# window panes
setw -g window-status-activity-style "underscore,fg=#b4befe,bg=#1e1e2e"
setw -g window-status-separator ""
## Non active pane
setw -g window-status-format '#[fg=#1e1e2e,bg=#1e1e2e]#[fg=#b4befe] #I  #{b:pane_current_path} #[fg=#1e1e2e,bg=#1e1e2e,nobold,nounderscore,noitalics]'
## Active pane
setw -g window-status-current-format '#[fg=#1e1e2e,bg=#b4befe]#[fg=#1e1e2e,bg=#b4befe] #I #[fg=#b4befe,bg=#45475a] #{b:pane_current_path} #[fg=#45475a,bg=#1e1e2e,nobold]'
```

- [ ] **Step 2: Render check (no old blue hexes remain)**

Run:
```sh
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/tmux/statusline.conf" | grep -iE '005DFF|77ABFF|181C38|394264|E8F1FF' && echo "STALE BLUE FOUND" || echo "clean"
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/tmux/statusline.conf" | grep -ciE '1e1e2e|89b4fa|b4befe|45475a'
```
Expected: first line prints `clean`; second prints a non-zero count.

- [ ] **Step 3: Idempotency check**

Run:
```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/tmux/statusline.conf"
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/tmux/statusline.conf"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config/tmux/statusline.conf"
```
Expected: second apply prints nothing; `status` prints nothing.

- [ ] **Step 4: Commit**

```sh
git add dot_config/tmux/statusline.conf
git commit -m "feat(theme): recolor tmux statusline to Catppuccin Mocha"
```

---

## Task 2: Theme starship with the Mocha palette

**Files:**
- Modify: `dot_config/starship.toml`

The spec's mechanism is "adopt the official Catppuccin Mocha palette block + `palette = \"catppuccin_mocha\"`". Keep the existing modules; just put the palette block at the **bottom** and the `palette` key at the **top** (starship requires `palette` as a top-level key before any `[section]`). Deeper per-module restyling is out of scope (YAGNI — the spec calls only for adopting the palette).

- [ ] **Step 1: Add the `palette` key at the top**

In `dot_config/starship.toml`, immediately after the `add_newline = true` line, add:

```toml
palette = "catppuccin_mocha"
```

So the head of the file reads:
```toml
# Starship prompt — minimal, iterate as needed.
add_newline = true
palette = "catppuccin_mocha"
```

- [ ] **Step 2: Append the official Mocha palette block at the end of the file**

Append (after the existing `[rust]` block):

```toml

[palettes.catppuccin_mocha]
rosewater = "#f5e0dc"
flamingo = "#f2cdcd"
pink = "#f5c2e7"
mauve = "#cba6f7"
red = "#f38ba8"
maroon = "#eba0ac"
peach = "#fab387"
yellow = "#f9e2af"
green = "#a6e3a1"
teal = "#94e2d5"
sky = "#89dceb"
sapphire = "#74c7ec"
blue = "#89b4fa"
lavender = "#b4befe"
text = "#cdd6f4"
subtext1 = "#bac2de"
subtext0 = "#a6adc8"
overlay2 = "#9399b2"
overlay1 = "#7f849c"
overlay0 = "#6c7086"
surface2 = "#585b70"
surface1 = "#45475a"
surface0 = "#313244"
base = "#1e1e2e"
mantle = "#181825"
crust = "#11111b"
```

- [ ] **Step 3: Render check**

Run:
```sh
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/starship.toml" | grep -E 'palette = "catppuccin_mocha"|\[palettes.catppuccin_mocha\]'
```
Expected: both lines present.

- [ ] **Step 4: Optional TOML sanity (if `starship` is installed)**

Run:
```sh
command -v starship >/dev/null && HOME="$SBX" STARSHIP_CONFIG="$SBX/.config/starship.toml" \
  sh -c 'chezmoi apply --source="$PWD" "$SBX/.config/starship.toml"; starship config' || echo "starship not installed — skip"
```
Expected: prints config without a parse error (or the skip line). A parse error means the `palette` key was placed after a `[section]` — move it up.

- [ ] **Step 5: Idempotency check**

Run:
```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/starship.toml"
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/starship.toml"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config/starship.toml"
```
Expected: second apply and `status` print nothing.

- [ ] **Step 6: Commit**

```sh
git add dot_config/starship.toml
git commit -m "feat(theme): adopt Catppuccin Mocha palette in starship"
```

---

## Task 3: Add Mocha fzf colors (new zsh module)

**Files:**
- Create: `dot_config/zsh/65-theme.zsh`

`dot_zshrc` sources `~/.config/zsh/*.zsh` in glob order, so a non-templated `65-theme.zsh` loads after `60-tools.zsh` (where fzf is set up) and before `70-prompt.zsh`. fzf-tab reads the same `FZF_DEFAULT_OPTS`, so this styles completion too.

- [ ] **Step 1: Create the file**

Create `dot_config/zsh/65-theme.zsh` with exactly:

```sh
# Catppuccin Mocha — fzf colors (also picked up by fzf-tab).
# Baked palette; see docs/superpowers/specs/2026-06-12-theme-source-of-truth-design.md
export FZF_DEFAULT_OPTS="
  --color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8
  --color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc
  --color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8
  --color=selected-bg:#45475a
  --color=border:#313244,label:#cdd6f4"
```

- [ ] **Step 2: Render check + zsh syntax check**

Run:
```sh
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/zsh/65-theme.zsh" | grep -c '\-\-color='
zsh -n dot_config/zsh/65-theme.zsh && echo "zsh syntax ok"
```
Expected: count `5`; then `zsh syntax ok`.

- [ ] **Step 3: Confirm load order (managed + sorts after 60)**

Run:
```sh
HOME="$SBX" chezmoi managed --source="$PWD" | grep -E '\.config/zsh/(60-tools|65-theme|70-prompt)\.zsh$'
```
Expected: all three listed, with `65-theme.zsh` between `60-tools.zsh` and `70-prompt.zsh`.

- [ ] **Step 4: Idempotency check**

Run:
```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/zsh/65-theme.zsh"
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/zsh/65-theme.zsh"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config/zsh/65-theme.zsh"
```
Expected: second apply and `status` print nothing.

- [ ] **Step 5: Commit**

```sh
git add dot_config/zsh/65-theme.zsh
git commit -m "feat(theme): set Catppuccin Mocha fzf colors"
```

---

## Task 4: Recolor the delta block (in place — no `delta` bool)

**Files:**
- Modify: `dot_gitconfig.tmpl` (the `[delta]` block, lines ~13–16)

Spec 3 has not landed, so the `[delta]` block stays unconditional; add Mocha colors and a TODO marker for the future bool wrap. Keep the existing `navigate`/`line-numbers`/`side-by-side` keys. Do **not** add `syntax-theme` — that needs an installed syntect theme and ties to the deferred bat upgrade; delta's built-in syntax highlighting is fine and keeps this self-contained.

- [ ] **Step 1: Replace the `[delta]` block**

Find this block in `dot_gitconfig.tmpl`:

```gitconfig
[delta]
    navigate = true
    line-numbers = true
    side-by-side = false
```

Replace it with:

```gitconfig
[delta]
    # TODO(Spec 3): gate this whole block on the `delta` data bool once Spec 3 lands.
    navigate = true
    line-numbers = true
    side-by-side = false
    # Catppuccin Mocha
    minus-style                   = syntax "#37273b"
    minus-emph-style              = syntax "#53394c"
    plus-style                    = syntax "#2c3438"
    plus-emph-style               = syntax "#404f4a"
    line-numbers-minus-style      = "#f38ba8"
    line-numbers-plus-style       = "#a6e3a1"
    line-numbers-zero-style       = "#6c7086"
    line-numbers-left-style       = "#6c7086"
    line-numbers-right-style      = "#6c7086"
    file-style                    = "#cdd6f4"
    file-decoration-style         = ul "#cdd6f4"
    hunk-header-decoration-style  = box ul "#45475a"
    hunk-header-line-number-style = bold "#a6adc8"
```

> The TODO is brace-free on purpose — putting a literal `{{ if … }}` in a `.tmpl` would force Go-template escaping (`{{ "{{" }}`) for no benefit and risk a render error. A plain-English retrofit note conveys the same intent safely.

- [ ] **Step 2: Render check (template still parses; Mocha hexes present)**

Run:
```sh
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.gitconfig" | grep -E 'minus-style|line-numbers-plus-style|TODO\(Spec 3\)'
```
Expected: the recolored lines and the TODO marker render verbatim (the TODO shows `{{ if (get . "delta") }}` as literal text). No chezmoi template error.

- [ ] **Step 3: git accepts the config**

Run:
```sh
HOME="$SBX" chezmoi apply --source="$PWD" "$SBX/.gitconfig"
git config --file "$SBX/.gitconfig" --get delta.minus-style
```
Expected: prints `syntax "#37273b"` (git parsed the block with no error).

- [ ] **Step 4: Idempotency check**

Run:
```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.gitconfig"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.gitconfig"
```
Expected: second apply and `status` print nothing.

- [ ] **Step 5: Commit**

```sh
git add dot_gitconfig.tmpl
git commit -m "feat(theme): recolor git-delta to Catppuccin Mocha"
```

---

## Task 5: Set Catppuccin Mocha as the nvim colorscheme

**Files:**
- Create: `dot_config/nvim/lua/plugins/catppuccin.lua`

LazyVim auto-loads every spec under `lua/plugins/`. Add the catppuccin plugin and point LazyVim's `colorscheme` opt at `catppuccin-mocha`. `priority = 1000` ensures the colorscheme loads before other UI plugins.

- [ ] **Step 1: Create the file**

Create `dot_config/nvim/lua/plugins/catppuccin.lua` with:

```lua
-- Catppuccin Mocha — baked colorscheme (theme source-of-truth Spec 1).
return {
  { "catppuccin/nvim", name = "catppuccin", priority = 1000 },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "catppuccin-mocha",
    },
  },
}
```

- [ ] **Step 2: Render check + Lua syntax check**

Run:
```sh
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/nvim/lua/plugins/catppuccin.lua" | grep -E 'catppuccin/nvim|catppuccin-mocha'
command -v luajit >/dev/null && luajit -bl dot_config/nvim/lua/plugins/catppuccin.lua >/dev/null && echo "lua ok" \
  || (command -v stylua >/dev/null && stylua --check dot_config/nvim/lua/plugins/catppuccin.lua && echo "stylua ok" \
  || echo "no lua/stylua available — skip syntax check")
```
Expected: both grep lines present; then `lua ok` / `stylua ok` / skip line.

> Note: `main` enforces stylua on nvim Lua in CI (commit `8c92a5f`). Match the repo's `stylua.toml` — the two-space indent above already conforms; run `stylua` if available.

- [ ] **Step 3: Idempotency check**

Run:
```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/nvim/lua/plugins/catppuccin.lua"
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/nvim/lua/plugins/catppuccin.lua"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config/nvim/lua/plugins/catppuccin.lua"
```
Expected: second apply and `status` print nothing.

- [ ] **Step 4: Commit**

```sh
git add dot_config/nvim/lua/plugins/catppuccin.lua
git commit -m "feat(theme): set Catppuccin Mocha as nvim colorscheme"
```

---

## Task 6: Whole-config idempotency sweep + human visual check

**Files:** none (verification only)

- [ ] **Step 1: Apply the full `.config` subtree twice + status**

Run:
```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config"
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config"
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.gitconfig"
```
Expected: second apply prints nothing; both `status` calls print nothing. (The "config file template has changed" warning, if any, is the benign hand-seeded-toml warning.)

- [ ] **Step 2: Flag the human-in-the-loop visual check**

The sandbox checks prove the files render and apply idempotently — they do **not** prove the colors look right. Tell the user to eyeball, in a real terminal:
- tmux statusline (session/user on the left, host on the right, active vs inactive windows)
- the starship prompt
- `fzf` / fzf-tab completion popup colors
- `git diff` via delta (added/removed line backgrounds, line numbers)
- `nvim` colorscheme

Do **not** claim colors are verified — only that render + idempotency passed.

---

## Self-Review (completed by plan author)

**Spec coverage:** tmux ✔ (Task 1), starship ✔ (Task 2), fzf ✔ (Task 3), delta ✔ (Task 4, ungated + retrofit TODO per "Spec 3 not landed"), nvim ✔ (Task 5), bat = ansi unchanged ✔ (stated, no task — correct). eza/`LS_COLORS` = YAGNI-skipped per spec ✔. Non-goals (no theme-switch var, no Latte) respected ✔. Verification block (sandbox render + idempotency) ✔ (Tasks' steps + Task 6); manual visual check flagged ✔.

**Placeholder scan:** every code step ships full file/block content; no TBD/TODO-as-work (the one `TODO(Spec 3)` is an intentional in-config retrofit marker, not a plan gap).

**Consistency:** hexes match the Mocha reference table across all tasks; `FZF_DEFAULT_OPTS`, `palette = "catppuccin_mocha"`, and `colorscheme = "catppuccin-mocha"` names are used consistently.
