# Ghostty Terminal Config Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Manage a Ghostty terminal config via chezmoi — Catppuccin Mocha + JetBrains Mono Nerd Font — so the terminal palette/font foundation is consistent and renders the Nerd Font glyphs the rest of the UI emits.

**Architecture:** A single plain (non-template) `dot_config/ghostty/config` in INI style. Ghostty silently ignores keys for platforms they don't apply to, so one file serves macOS + Linux; Windows is excluded via `.chezmoiignore`. The `ghostty` cask is added to the Homebrew `Brewfile` (macOS desktop install path). Spec 3's `profile` var does not exist in code yet, so the desktop-profile gate is deferred with a documented note — OS-gating alone is harmless because servers won't have Ghostty installed.

**Tech Stack:** chezmoi (source repo), Ghostty (INI config + built-in `catppuccin-mocha` theme), Homebrew `brew bundle` (Brewfile).

**Verification note:** There is no unit-test framework in this repo. "Tests" here are chezmoi sandbox-HOME apply/status idempotency checks (per CLAUDE.md). **GUI rendering — actual glyph shaping and palette colors — cannot be verified in a headless sandbox; it is a manual human check on a machine with Ghostty installed.** This is stated in the spec (`docs/superpowers/specs/2026-06-12-ghostty-terminal-design.md`) and must be surfaced at completion.

---

## File Structure

- **Create:** `dot_config/ghostty/config` — the entire Ghostty configuration (theme, font, padding, cursor, shell-integration, macOS keys). Plain file, not `.tmpl`.
- **Modify:** `Brewfile` — add a desktop-apps section with `cask "ghostty"`.
- **Modify:** `.chezmoiignore` — exclude `.config/ghostty/**` on Windows (inside the existing `{{ if eq .chezmoi.os "windows" }}` block); add a comment noting the deferred desktop-profile gate (Spec 3).

No script changes: `run_once_before_10-install-packages.sh.tmpl` already runs `brew bundle --file=…/Brewfile` on darwin, so adding the cask to the Brewfile is sufficient for the install path.

---

### Task 1: Create the Ghostty config file

**Files:**
- Create: `dot_config/ghostty/config`

- [ ] **Step 1: Write the config file**

Create `dot_config/ghostty/config` with exactly this content (transcribed from the spec's "Config contents"):

```ini
# Ghostty terminal config — managed by chezmoi (source: dot_config/ghostty/config).
# Plain file (not a template): Ghostty ignores keys that don't apply to the running
# platform, so one file serves macOS + Linux. Windows is excluded via .chezmoiignore.
#
# Division of labor: Ghostty owns window/font/theme/padding/OS-window shortcuts.
# tmux owns sessions/windows/panes/copy-mode. Do NOT bind splits/panes here — they
# would collide with the tmux prefix workflow (see dot_config/tmux/*.conf).

theme = catppuccin-mocha                 # built-in theme; ties to the Spec 1 ANSI palette
font-family = "JetBrainsMono Nerd Font"
font-size = 13                           # tune to taste
font-feature = calt, liga                # ligatures on

window-padding-x = 8
window-padding-y = 6
window-padding-balance = true
mouse-hide-while-typing = true
cursor-style = block
cursor-style-blink = false

shell-integration = zsh
shell-integration-features = cursor,sudo,title

# macOS-only keys (silently ignored elsewhere)
macos-option-as-alt = true               # make Alt-keybindings work
macos-titlebar-style = transparent
```

- [ ] **Step 2: Verify it renders through chezmoi in a sandbox HOME**

```sh
SBX=$(mktemp -d); mkdir -p "$SBX/.config/chezmoi"
cat > "$SBX/.config/chezmoi/chezmoi.toml" <<'TOML'
[data]
    work = false
    email = "lebocq.tit@gmail.com"
    name = "titouanlebocq"
[onepassword]
    prompt = false
TOML
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/ghostty/config"
```

Expected: prints the config file verbatim (it's plain, so no template expansion). Exit 0.

- [ ] **Step 3: Apply it (scoped) and confirm idempotency**

```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/ghostty"
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/ghostty"   # second apply
HOME="$SBX" chezmoi status --source="$PWD" "$SBX/.config/ghostty"   # must print nothing
test -f "$SBX/.config/ghostty/config" && echo "FILE PRESENT"
```

Expected: first apply creates `~/.config/ghostty/config`; second apply is a no-op; `status` prints nothing (empty = idempotent); `FILE PRESENT` echoes. (A "config file template has changed" warning from the hand-seeded `chezmoi.toml` is benign.)

- [ ] **Step 4: Validate Ghostty syntax if Ghostty is installed (optional, non-blocking)**

```sh
command -v ghostty >/dev/null && ghostty +show-config --config-file="$SBX/.config/ghostty/config" || echo "ghostty not installed — skipping syntax validation (expected in headless/CI)"
```

Expected: if installed, exits 0 and echoes the parsed config; if not installed, prints the skip message. Do not block on this.

- [ ] **Step 5: Commit**

```bash
git add dot_config/ghostty/config
git commit -m "feat(ghostty): add Catppuccin Mocha terminal config"
```

---

### Task 2: Add the ghostty cask to the Brewfile

**Files:**
- Modify: `Brewfile`

- [ ] **Step 1: Append a desktop-apps section**

Add the following block to the end of `Brewfile` (after the `secrets` section). Keep the existing sections untouched:

```ruby
# desktop apps (GUI; macOS-only — Linux install is manual, see docs)
cask "ghostty"
```

- [ ] **Step 2: Verify the cask line is present and the file still parses as a Brewfile**

```sh
grep -n 'cask "ghostty"' Brewfile
```

Expected: prints the matching line. (No `brew bundle` run here — it would mutate the real machine; the install path is already wired in `run_once_before_10-install-packages.sh.tmpl`.)

- [ ] **Step 3: Commit**

```bash
git add Brewfile
git commit -m "feat(brew): add ghostty cask to desktop packages"
```

---

### Task 3: Gate Ghostty off Windows in .chezmoiignore

**Files:**
- Modify: `.chezmoiignore`

- [ ] **Step 1: Add the Windows exclusion and the deferred-profile note**

In `.chezmoiignore`, inside the existing `{{ if eq .chezmoi.os "windows" }}` block, add `.config/ghostty/**` alongside the other Windows-excluded entries. Then add a comment above/near it documenting the deferred desktop-profile gate.

The Windows block should become:

```
{{ if eq .chezmoi.os "windows" }}
.zshenv
.zprofile
.zshrc
.config/zsh/**
.config/ghostty/**
{{ end }}
```

And add this comment near the Brewfile-ignored line (or anywhere top-level that's logical), documenting the deferral:

```
# Ghostty (.config/ghostty) is a GUI terminal — desktop-only. It is excluded on
# Windows above. The off-desktop gate (profile != "desktop") is deferred until
# Spec 3's `profile` var lands; until then OS-gating alone is harmless because
# headless hosts won't have Ghostty installed.
```

- [ ] **Step 2: Verify Windows excludes Ghostty but macOS/Linux do not**

```sh
SBX=$(mktemp -d); mkdir -p "$SBX/.config/chezmoi"
cat > "$SBX/.config/chezmoi/chezmoi.toml" <<'TOML'
[data]
    work = false
    email = "lebocq.tit@gmail.com"
    name = "titouanlebocq"
[onepassword]
    prompt = false
TOML
echo "=== this OS (darwin): ghostty SHOULD be managed ==="
HOME="$SBX" chezmoi managed --source="$PWD" | grep -i ghostty || echo "MISSING (unexpected on darwin)"
echo "=== simulate windows: ghostty SHOULD be ignored ==="
HOME="$SBX" chezmoi managed --source="$PWD" --no-tty 2>/dev/null | grep -i ghostty >/dev/null \
  && echo "(managed on darwin — correct)"
```

For the Windows path, confirm by rendering `.chezmoiignore` for a windows target:

```sh
HOME="$SBX" chezmoi execute-template --source="$PWD" < .chezmoiignore | grep -A6 'windows' 
```

Expected: on darwin, `chezmoi managed` lists `.config/ghostty/config`; the rendered `.chezmoiignore` template shows `.config/ghostty/**` inside the windows branch. (chezmoi can't fully simulate a different OS without `--os`, so the executed-template check is the authoritative confirmation that the entry lands in the windows branch.)

- [ ] **Step 3: Confirm full-tree idempotency on this OS**

```sh
HOME="$SBX" chezmoi apply  --source="$PWD" "$SBX/.config/ghostty"
HOME="$SBX" chezmoi status --source="$PWD"
```

Expected: `status` over the whole tree prints nothing for ghostty (empty = idempotent).

- [ ] **Step 4: Commit**

```bash
git add .chezmoiignore
git commit -m "chore(chezmoi): gate ghostty off Windows; note deferred desktop gate"
```

---

## Self-Review

**Spec coverage:**
- Plain non-template `dot_config/ghostty/config` → Task 1 ✓
- `theme = catppuccin-mocha`, JetBrains Mono Nerd Font, font-size/features, padding, cursor, mouse-hide → Task 1 (verbatim from spec) ✓
- `shell-integration` + features → Task 1 ✓
- `macos-*` keys → Task 1 ✓
- No split/pane keybindings (tmux owns) → enforced by omission + header comment in Task 1 ✓
- `ghostty` cask on the desktop/macOS package branch → Task 2 (Brewfile, consumed by darwin `brew bundle`) ✓
- `.chezmoiignore`: off Windows now, off-desktop deferred to Spec 3 → Task 3 ✓
- Sandbox-HOME verification → Tasks 1 & 3 ✓
- GUI rendering is a manual check, stated explicitly → plan header + completion note ✓

**Placeholder scan:** No TBD/TODO/"handle edge cases"/"similar to" — config content and commands are literal. ✓

**Type/name consistency:** Single config file; `font-family` value `"JetBrainsMono Nerd Font"` matches the Nerd Font cask `font-jetbrains-mono-nerd-font` already in the Brewfile; ignore path `.config/ghostty/**` matches source `dot_config/ghostty/`. ✓

**Open deviations from a strict TDD plan (intentional):** no failing-test-first loop because there is no test runner and the deliverable is declarative config; verification is sandbox idempotency. Stated in the header.
