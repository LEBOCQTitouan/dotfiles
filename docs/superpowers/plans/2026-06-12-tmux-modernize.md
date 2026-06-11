# tmux modernize — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Modernize the chezmoi-managed tmux config — add TPM + session persistence, fix terminal/RGB and Esc-latency, drop the deprecated macOS clipboard shim, add copy-mode/indexing ergonomics — without changing the custom blue statusline.

**Architecture:** Pure tmux config edits under `dot_config/tmux/**` plus one new chezmoi `run_once` shell template that clones TPM. A self-healing bootstrap block at the bottom of `tmux.conf` installs/initializes plugins on first launch. OS-specific behavior (clipboard) stays non-templated via in-file `if-shell` guards, matching the existing macOS-guard pattern. The new `run_once` script is the only template, OS-gated like the existing package scripts.

**Tech Stack:** tmux 3.x, TPM (tmux-plugins/tpm), tmux-sensible/-resurrect/-continuum, chezmoi (POSIX `sh` templates), zsh.

**Spec:** `docs/superpowers/specs/2026-06-12-tmux-modernize-design.md` (on branch `brainstorm-with-superpowers`; content reproduced where needed below).

**Scope guard (user instruction, highest priority):** Touch ONLY `dot_config/tmux/**` and the new `run_once_before_15-install-tpm.sh.tmpl`. `statusline.conf` stays byte-for-byte unchanged. The final commit includes only those paths (NOT this plan file).

**Testability note:** tmux config has no unit-test harness. "Verification" = chezmoi sandbox render (`chezmoi cat` / `managed` / `execute-template`) + an idempotency apply into a throwaway `$HOME`. Runtime acceptance criteria that need a live tmux server (truecolor, yank-to-clipboard, resurrect restore) are verified by asserting the rendered config contains the correct directives; they are documented as manual runtime checks where a server is required. This is stated explicitly per the "if it isn't testable, say so" rule.

---

## File Structure

| File | Action | Responsibility |
|------|--------|----------------|
| `dot_config/tmux/tmux.conf` | Modify | Terminal/RGB, escape-time, base-index, history, set-clipboard; TPM plugin list + self-healing bootstrap as the LAST lines. |
| `dot_config/tmux/macos.conf` | Modify | Drop `reattach-to-user-namespace` `default-command`; keep undercurl overrides. |
| `dot_config/tmux/utility.conf` | Modify | Add copy-mode-vi `v` begin-selection + OS-guarded `y` yank-to-system-clipboard. Keep lazygit popup. |
| `dot_config/tmux/statusline.conf` | Untouched | Custom blue statusline — must not change. |
| `run_once_before_15-install-tpm.sh.tmpl` | Create | Clone TPM into `~/.config/tmux/plugins/tpm` if absent, non-Windows only. |

---

## Task 1: Modernize `tmux.conf` core settings

**Files:**
- Modify: `dot_config/tmux/tmux.conf`

Current relevant lines:
```
set -g default-terminal "xterm-256color" # ...
# set -g default-terminal "screen-256color" # ...
set -ga terminal-overrides ",xterm-256color:Tc"

set -g focus-events on
set -g mouse on # adding scroll with mouse
```
…and the imports block near the end:
```
# imports
if-shell "uname -s | grep -q Darwin" "source ~/.config/tmux/macos.conf"
source ~/.config/tmux/statusline.conf
source ~/.config/tmux/utility.conf

# Toggle mouse mode with Prefix+m
bind m set -g mouse \; display-message "Mouse mode: #{?mouse,on,off}"
```

- [ ] **Step 1: Replace the terminal block** (top of file). Change the three terminal lines to:

```
# Enabling truecolor (24-bit) support
set -g default-terminal "tmux-256color"
set -ag terminal-overrides ",*256col*:Tc"
```

Rationale: `tmux-256color` is the correct terminfo for tmux 3.x; the `*256col*:Tc` glob advertises RGB to any 256-color outer terminal. Remove the old `xterm-256color` lines and the commented `screen-256color` line.

- [ ] **Step 2: Add core ergonomics** right after `set -g mouse on`:

```
set -sg escape-time 10        # low Esc latency — fixes nvim insert-mode lag
set -g  base-index 1          # windows start at 1
setw -g pane-base-index 1     # panes start at 1
set -g  renumber-windows on   # closing a window renumbers the rest
set -g  history-limit 50000   # larger scrollback buffer
set -g  set-clipboard on      # let tmux talk to the system clipboard (OSC 52 / native)
```

- [ ] **Step 3: Append the TPM plugin list + self-healing bootstrap as the LAST lines of the file** (after the `bind m` mouse-toggle line):

```

# ── Plugins (TPM) ───────────────────────────────────────────────────────────
set -g @plugin 'tmux-plugins/tpm'
set -g @plugin 'tmux-plugins/tmux-sensible'
set -g @plugin 'tmux-plugins/tmux-resurrect'
set -g @plugin 'tmux-plugins/tmux-continuum'

# resurrect/continuum: capture pane contents and auto-restore on server start
set -g @resurrect-capture-pane-contents 'on'
set -g @continuum-restore 'on'

# Bootstrap: clone TPM if missing (covers manual installs; run_once also does this),
# then install any not-yet-installed plugins on first launch. Checking a *plugin*
# dir (not the tpm dir) is deliberate — run_once clones tpm but not the plugins.
if "test ! -d ~/.config/tmux/plugins/tpm" \
  "run 'git clone -q https://github.com/tmux-plugins/tpm ~/.config/tmux/plugins/tpm'"
if "test ! -d ~/.config/tmux/plugins/tmux-sensible" \
  "run '~/.config/tmux/plugins/tpm/bin/install_plugins'"

# Initialize TPM — keep this as the VERY LAST line of tmux.conf
run '~/.config/tmux/plugins/tpm/tpm'
```

Note: `escape-time 10` is set explicitly above tmux-sensible's load, and tmux-sensible only sets escape-time when it's still at the tmux default — so our `10` survives.

- [ ] **Step 4: Verify the file renders and is self-consistent.** Run:

```bash
tmux -f dot_config/tmux/tmux.conf -L plan-check start-server \; kill-server 2>&1 | head; echo "exit=$?"
```

Expected: no parse errors printed (a missing TPM dir is fine — the `if`/`run` lines just no-op or attempt a clone; they do not abort parsing). If `git` network is unavailable the clone line is harmless. Acceptable output: empty or only benign messages, `exit=0`.

(If running a server is undesirable in CI, substitute `tmux -f dot_config/tmux/tmux.conf -L plan-check source-file dot_config/tmux/tmux.conf` after starting; the full sandbox check in Task 5 is authoritative.)

---

## Task 2: Drop the deprecated clipboard shim in `macos.conf`

**Files:**
- Modify: `dot_config/tmux/macos.conf`

Current content:
```
# osx clipboard
set-option -g default-command "which reattach-to-user-namespace > /dev/null && reattach-to-user-namespace -l $SHELL || $SHELL"

# Undercurl
set -as terminal-overrides ',*:Smulx=\E[4::%p1%dm'  # undercurl support
set -as terminal-overrides ',*:Setulc=\E[58::2::%p1%{65536}%/%d::%p1%{256}%/%{255}%&%d::%p1%{255}%&%d%;m'  # underscore colours - needs tmux-3.0
```

- [ ] **Step 1: Delete the `# osx clipboard` comment and the `set-option -g default-command ...` line.** Modern tmux uses the native pasteboard; the reattach shim is obsolete. Keep the undercurl block. Resulting file:

```
# Undercurl
set -as terminal-overrides ',*:Smulx=\E[4::%p1%dm'  # undercurl support
set -as terminal-overrides ',*:Setulc=\E[58::2::%p1%{65536}%/%d::%p1%{256}%/%{255}%&%d::%p1%{255}%&%d%;m'  # underscore colours - needs tmux-3.0
```

- [ ] **Step 2: Verify no reattach reference remains anywhere.** Run:

```bash
grep -rn "reattach-to-user-namespace" dot_config/tmux/ ; echo "matches=$?"
```

Expected: no output, `matches=1` (grep exit 1 = no matches). FAIL if any line prints.

---

## Task 3: Add copy-mode-vi selection + system-clipboard yank in `utility.conf`

**Files:**
- Modify: `dot_config/tmux/utility.conf`

Current content:
```
# Display lazygit
bind -r g display-popup -d '#{pane_current_path}' -w80% -h80% -E lazygit
```

- [ ] **Step 1: Append the copy-mode bindings** after the lazygit line. `mode-keys vi` is already set in `tmux.conf`, so `copy-mode-vi` is the right table. The `y` yank is OS-guarded in-file (same pattern as the macOS source guard) — pbcopy on darwin, wl-copy/xclip on linux:

```

# Copy-mode (vi): v starts selection, y yanks to the system clipboard.
bind-key -T copy-mode-vi v send-keys -X begin-selection
if-shell "uname -s | grep -q Darwin" \
  "bind-key -T copy-mode-vi y send-keys -X copy-pipe-and-cancel 'pbcopy'" \
  "bind-key -T copy-mode-vi y send-keys -X copy-pipe-and-cancel 'wl-copy 2>/dev/null || xclip -selection clipboard -in 2>/dev/null'"
```

- [ ] **Step 2: Verify the bindings parse and resolve per-OS.** Run (macOS dev box):

```bash
tmux -f dot_config/tmux/tmux.conf -L plan-check start-server \; \
  list-keys -T copy-mode-vi 2>/dev/null | grep -E '(^|\s)(v|y)\b' ; \
tmux -L plan-check kill-server 2>/dev/null
```

Expected: lines for `v` (`begin-selection`) and `y` (`copy-pipe-and-cancel ... pbcopy` on macOS). FAIL if either binding is absent.

---

## Task 4: Create the `run_once` TPM installer template

**Files:**
- Create: `run_once_before_15-install-tpm.sh.tmpl`

- [ ] **Step 1: Write the script.** Mirror the existing `run_once_before_10-install-packages.sh.tmpl` conventions: `#!/bin/sh`, `set -eu`, OS gate via `{{ if ... }}`. Non-Windows only; idempotent clone guard so re-runs and pre-existing installs are safe:

```sh
#!/bin/sh
set -eu
{{ if ne .chezmoi.os "windows" -}}
# Install TPM (tmux plugin manager) — Homebrew has no tpm formula, so clone it.
# The tmux.conf bootstrap block installs the actual plugins on first launch.
TPM_DIR="${HOME}/.config/tmux/plugins/tpm"
if [ ! -d "$TPM_DIR" ]; then
  git clone --depth 1 https://github.com/tmux-plugins/tpm "$TPM_DIR"
fi
{{ end -}}
```

- [ ] **Step 2: Verify it renders per-OS.** Run:

```bash
chezmoi execute-template --init --promptBool work=false --promptString email=x@y.z \
  < run_once_before_15-install-tpm.sh.tmpl
```

Expected (on darwin/linux): the `git clone --depth 1 ...` block is present and the `{{ }}` guards are gone. On a Windows render the body collapses to just the shebang + `set -eu`. FAIL if template delimiters remain or `set -eu` is missing.

- [ ] **Step 3: POSIX-lint the rendered script.** Run:

```bash
chezmoi execute-template --init --promptBool work=false --promptString email=x@y.z \
  < run_once_before_15-install-tpm.sh.tmpl | sh -n - && echo "sh-syntax=OK"
```

Expected: `sh-syntax=OK`. FAIL on any `sh` syntax error.

---

## Task 5: Sandbox verification + idempotency + commit

**Files:** none modified — verification + commit only.

This is the authoritative acceptance gate. It runs entirely inside a throwaway `$HOME`; it must NEVER touch the real home directory. The seeded config makes chezmoi non-interactive.

- [ ] **Step 1: Build the sandbox and seed the chezmoi config.** Run:

```bash
SRC="$PWD"
SBX="$(mktemp -d)"
mkdir -p "$SBX/.config/chezmoi"
cat > "$SBX/.config/chezmoi/chezmoi.toml" <<'TOML'
[data]
    work = false
    email = "lebocq.tit@gmail.com"
    name = "titouanlebocq"
[onepassword]
    prompt = false
TOML
echo "SBX=$SBX"
```

- [ ] **Step 2: Confirm the new + existing tmux paths are managed.** Run:

```bash
HOME="$SBX" chezmoi managed --source="$SRC" 2>/dev/null \
  | grep -E '\.config/tmux/|tpm' 
```

Expected: lists `.config/tmux/tmux.conf`, `macos.conf`, `statusline.conf`, `utility.conf`. (The `run_once` script is a script, not a managed file — it appears in `chezmoi state`/apply, not necessarily `managed`; do not fail Task 5 on its absence here — Step 4 covers it.)

- [ ] **Step 3: Render each tmux file and assert key directives.** Run:

```bash
HOME="$SBX" chezmoi cat --source="$SRC" "$SBX/.config/tmux/tmux.conf" > /tmp/tmux.rendered
grep -q 'default-terminal "tmux-256color"'          /tmp/tmux.rendered && echo OK-term
grep -q 'escape-time 10'                            /tmp/tmux.rendered && echo OK-esc
grep -q 'base-index 1'                              /tmp/tmux.rendered && echo OK-baseidx
grep -q 'pane-base-index 1'                         /tmp/tmux.rendered && echo OK-paneidx
grep -q 'renumber-windows on'                       /tmp/tmux.rendered && echo OK-renum
grep -q 'history-limit 50000'                       /tmp/tmux.rendered && echo OK-hist
grep -q 'set-clipboard on'                          /tmp/tmux.rendered && echo OK-clip
grep -q "@plugin 'tmux-plugins/tmux-resurrect'"     /tmp/tmux.rendered && echo OK-resurrect
grep -q "@continuum-restore 'on'"                   /tmp/tmux.rendered && echo OK-continuum
tail -n1 /tmp/tmux.rendered | grep -q "run '~/.config/tmux/plugins/tpm/tpm'" && echo OK-tpm-last
HOME="$SBX" chezmoi cat --source="$SRC" "$SBX/.config/tmux/macos.conf" | grep -q reattach && echo BAD-reattach || echo OK-no-reattach
```

Expected: all `OK-*` lines print; `OK-no-reattach` (NOT `BAD-reattach`); `OK-tpm-last` confirms the tpm init is the final line.

- [ ] **Step 4: Confirm statusline.conf is byte-for-byte unchanged.** Run:

```bash
git diff --stat -- dot_config/tmux/statusline.conf
```

Expected: empty output (no changes to statusline.conf).

- [ ] **Step 5: Idempotency apply into the sandbox (no network, no real-home writes).** Pre-create the tpm dir so the `run_once` clone is skipped — this makes apply offline-safe while still exercising the apply path. Apply only the tmux subtree to avoid unrelated templates (e.g. gitconfig/onepassword):

```bash
mkdir -p "$SBX/.config/tmux/plugins/tpm"           # skip the git clone in run_once
HOME="$SBX" chezmoi apply --source="$SRC" "$SBX/.config/tmux" 2>&1 | tail
echo "--- second apply should be a no-op ---"
HOME="$SBX" chezmoi apply --source="$SRC" "$SBX/.config/tmux" 2>&1 | tail
HOME="$SBX" chezmoi status --source="$SRC" "$SBX/.config/tmux"
echo "status-empty=$?"
```

Expected: first apply writes the four tmux files; second apply prints nothing new; `chezmoi status` for the tmux subtree is empty → idempotent. FAIL if `status` shows pending changes after apply.

- [ ] **Step 6: Clean up the sandbox.** Run:

```bash
rm -rf "$SBX"; echo "cleaned"
```

- [ ] **Step 7: Final scope check + commit.** Confirm only the allowed paths changed, then commit on this worktree's branch. Run:

```bash
git status --porcelain
```

Expected: changes ONLY under `dot_config/tmux/` (tmux.conf, macos.conf, utility.conf) and the new `run_once_before_15-install-tpm.sh.tmpl`. The plan/spec docs must NOT be staged. Then:

```bash
git add dot_config/tmux/tmux.conf dot_config/tmux/macos.conf dot_config/tmux/utility.conf \
        run_once_before_15-install-tpm.sh.tmpl
git commit -m "feat(tmux): modernize config — TPM, truecolor, clipboard, ergonomics

- default-terminal tmux-256color + RGB overrides
- explicit escape-time 10; base-index/pane-base-index 1; renumber-windows; history 50000
- native set-clipboard + copy-mode-vi v/y (pbcopy / wl-copy|xclip)
- drop deprecated reattach-to-user-namespace shim; keep undercurl
- TPM + tmux-sensible/-resurrect/-continuum with self-healing first-launch bootstrap
- run_once_before_15-install-tpm clones TPM on non-Windows hosts

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>"
```

---

## Acceptance criteria (from spec) → how this plan satisfies them

- [ ] Fresh `tmux` launch auto-installs plugins → Task 1 Step 3 bootstrap (`install_plugins` when plugin dir absent) + Task 4 run_once clone. *(Runtime check; config presence verified Task 5 Step 3.)*
- [ ] `escape-time` → `10` → Task 1 Step 2; verified Task 5 (`OK-esc`).
- [ ] Truecolor inside tmux → Task 1 Step 1 (`tmux-256color` + `*256col*:Tc`); verified `OK-term`. *(Live `tmux info | grep Tc` is a manual runtime check.)*
- [ ] Yank in copy-mode lands in system clipboard (macOS) → Task 3 (`copy-pipe-and-cancel pbcopy`) + `set-clipboard on`; binding verified Task 3 Step 2. *(Live clipboard is a manual runtime check.)*
- [ ] Windows/panes index from 1; renumber on close → Task 1 Step 2; verified `OK-baseidx`/`OK-paneidx`/`OK-renum`.
- [ ] Session survives `kill-server` + restart → Task 1 Step 3 resurrect/continuum; verified `OK-resurrect`/`OK-continuum`. *(Live restore is a manual runtime check.)*
- [ ] Existing keybinds still work → hjkl nav, lazygit popup, reload, mouse toggle untouched (Tasks preserve them; utility.conf only appends).
- [ ] No `reattach-to-user-namespace` remains; statusline unchanged → Task 2 (verified `matches=1`) + Task 5 Step 4 (`git diff --stat` empty).
- [ ] `chezmoi apply` idempotent → Task 5 Step 5 (`status-empty`, second apply no-op).

## Out of scope (do not implement)
Prefix remap, vim-tmux-navigator nvim integration, catppuccin/theme swap, tmux-fzf, statusline rewrite.
