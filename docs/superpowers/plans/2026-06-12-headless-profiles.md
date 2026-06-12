# Headless Profiles Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Introduce a `profile` chezmoi data var (`desktop` / `server-dev` / `server-ops`) plus a non-chezmoi ephemeral bootstrap, so the dotfiles degrade cleanly on headless boxes — no delta, no TPM clone, no LazyVim on `server-ops`.

**Architecture:** A single `profile` prompt in `.chezmoi.toml.tmpl` derives two helper bools (`delta`, `heavy`). Every heavy/desktop-only block is gated on those bools or on `eq .profile "server-ops"`. nvim gets a templated `init.lua` that loads a minimal config tree on `server-ops` and the full LazyVim bootstrap otherwise, with `lua/plugins/**` + `lazy-lock.json` excluded via `.chezmoiignore`. A standalone `scripts/headless-bootstrap.sh` ships as a repo asset (excluded from apply) for throwaway containers.

**Tech Stack:** chezmoi (Go text/template), POSIX sh, zsh, bash, Lua (Neovim), tmux.

---

## File Structure

- `.chezmoi.toml.tmpl` — **modify**: add `profile` prompt + `delta`/`heavy` derived bools.
- `.chezmoiignore` — **modify**: exclude nvim `lua/plugins/**` + `lazy-lock.json` on `server-ops`; exclude `scripts/**` everywhere.
- `run_once_before_10-install-packages.sh.tmpl` — **modify**: branch the Linux apt list by profile.
- `run_once_before_15-install-tpm.sh.tmpl` — **modify**: gate TPM clone on `.heavy`.
- `dot_gitconfig.tmpl` — **modify**: gate `pager`, `diffFilter`, `[delta]` on `.delta`.
- `dot_config/nvim/init.lua` → `dot_config/nvim/init.lua.tmpl` — **rename + modify**: branch full vs minimal bootstrap on profile.
- `dot_config/tmux/tmux.conf` → `dot_config/tmux/tmux.conf.tmpl` — **rename + modify**: wrap TPM block in `{{ if .heavy }}`.
- `dot_bashrc.tmpl` — **create**: managed bash fallback (all profiles).
- `scripts/headless-bootstrap.sh` — **create**: standalone ephemeral bootstrap (never applied).
- `README.md` — **modify**: document the ephemeral one-liner.

Decisions locked:
- `delta = (ne .profile "server-ops")`, `heavy = (or (eq .profile "desktop") (eq .profile "server-dev"))`. Identical predicates given 3 valid values; kept distinct for readability/intent.
- Minimal nvim colorscheme: built-in `habamax` + `termguicolors` (terminal already Mocha). No vendoring, no plugin manager.
- Signing stays on the existing `.sign` prompt (out of scope); server verification seeds `sign=false`.
- Unknown profile → treated as `desktop` (the `heavy`/`delta` predicates both fall back to "heavy" for any non-`server-ops` value).

---

## Verification harness (used by several tasks)

Reusable sandbox seeder. `$PROF` and `$SIGN` vary per profile.

```sh
mk_sbx() {  # usage: mk_sbx <profile> <sign-bool>
  SBX=$(mktemp -d); mkdir -p "$SBX/.config/chezmoi"
  cat > "$SBX/.config/chezmoi/chezmoi.toml" <<TOML
[data]
    work = false
    email = "lebocq.tit@gmail.com"
    name = "titouanlebocq"
    profile = "$1"
    sign = $2
    signingkey = ""
[onepassword]
    prompt = false
TOML
  echo "$SBX"
}
```

`--exclude=scripts` keeps every apply offline (darwin's `brew bundle` run_once never fires).

---

## Task 1: Add `profile` + derived bools to chezmoi data

**Files:**
- Modify: `.chezmoi.toml.tmpl`

- [ ] **Step 1: Add the prompt + bools**

Replace the file with:

```
{{- $work := promptBoolOnce . "work" "Is this a work machine (EDF)" -}}
{{- $email := promptStringOnce . "email" "Git email" "lebocq.titouan@gmail.com" -}}
{{- $profile := promptStringOnce . "profile" "Profile (desktop|server-dev|server-ops)" "desktop" -}}
{{- $sign := promptBoolOnce . "sign" "Enable 1Password SSH commit signing" true -}}
{{- $signingkey := "" -}}
{{- if $sign -}}
{{-   $signingkey = promptStringOnce . "signingkey" "SSH signing public key (ssh-ed25519 AAAA...)" "" -}}
{{- end -}}
{{/* delta everywhere except server-ops; heavy = TPM/LazyVim tier. Both coincide
     for the three valid profiles; unknown values fall through to the heavy path. */}}
{{- $delta := ne $profile "server-ops" -}}
{{- $heavy := or (eq $profile "desktop") (eq $profile "server-dev") -}}
[data]
    work = {{ $work }}
    email = {{ $email | quote }}
    name = "titouanlebocq"
    profile = {{ $profile | quote }}
    delta = {{ $delta }}
    heavy = {{ $heavy }}
    sign = {{ $sign }}
    signingkey = {{ $signingkey | quote }}
[onepassword]
    prompt = true
```

- [ ] **Step 2: Verify rendering per profile**

```sh
for p in desktop server-dev server-ops; do
  SBX=$(mk_sbx "$p" false)
  echo "== $p =="
  HOME="$SBX" chezmoi execute-template --source="$PWD" \
    '{{ .profile }} delta={{ .delta }} heavy={{ .heavy }}'
  echo
done
```

Expected:
```
== desktop ==
desktop delta=true heavy=true
== server-dev ==
server-dev delta=true heavy=true
== server-ops ==
server-ops delta=false heavy=false
```

- [ ] **Step 3: Commit**

```sh
git add .chezmoi.toml.tmpl
git commit -m "feat(chezmoi): add profile data var with delta/heavy bools"
```

---

## Task 2: Gate delta blocks in gitconfig on `.delta`

**Files:**
- Modify: `dot_gitconfig.tmpl:10-16`

- [ ] **Step 1: Wrap the three delta-dependent pieces**

`[core] pager`, `[interactive] diffFilter`, and the whole `[delta]` block become conditional. Replace lines 7-16 (the `[core]` … `[delta]` region) with:

```
[core]
    autocrlf = input
    excludesfile = ~/.gitignore_global
{{- if .delta }}
    pager = delta
[interactive]
    diffFilter = delta --color-only
[delta]
    navigate = true
    line-numbers = true
    side-by-side = false
{{- end }}
[merge]
    conflictstyle = zdiff3
```

Leave everything else (`[merge]`, `[diff]`, `[color]`, `[init]`, `[alias]`, the `.sign` block, the `.work` includeIf) unchanged.

- [ ] **Step 2: Verify desktop renders delta, server-ops does not**

```sh
SBX=$(mk_sbx desktop true)
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.gitconfig" | grep -c 'pager = delta'   # 1
SBX=$(mk_sbx server-ops false)
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.gitconfig" | grep -c 'delta'            # 0
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.gitconfig" | grep -c 'gpgsign'          # 0 (sign=false)
```

Expected counts: `1`, `0`, `0`. Confirm server-ops gitconfig still has `excludesfile`, `zdiff3`, `defaultBranch = main`, and the aliases.

- [ ] **Step 3: Commit**

```sh
git add dot_gitconfig.tmpl
git commit -m "feat(git): gate delta pager/diffFilter/block behind profile"
```

---

## Task 3: Branch packages by profile

**Files:**
- Modify: `run_once_before_10-install-packages.sh.tmpl`
- Modify: `run_once_before_15-install-tpm.sh.tmpl`

- [ ] **Step 1: Branch the Linux apt list**

Replace the `{{ else if eq .chezmoi.os "linux" -}} … {{ end -}}` region (current lines 6-13) with:

```
{{ else if eq .chezmoi.os "linux" -}}
if command -v apt-get >/dev/null; then
  sudo apt-get update
{{ if eq .profile "server-ops" -}}
  # server-ops: slim shell ergonomics only — no delta, no language tooling.
  sudo apt-get install -y zsh tmux fzf zoxide eza bat neovim curl
  command -v starship >/dev/null || curl -sS https://starship.rs/install.sh | sh -s -- -y
{{ else if eq .profile "server-dev" -}}
  # server-dev: full dev shell minus atuin sync / 1Password / GUI.
  sudo apt-get install -y zsh fzf zoxide ripgrep fd-find direnv tmux neovim git-delta zsh-autosuggestions zsh-syntax-highlighting curl eza bat
  command -v starship >/dev/null || curl -sS https://starship.rs/install.sh | sh -s -- -y
{{ else -}}
  # desktop (Linux): full set incl. atuin shell-history sync.
  sudo apt-get install -y zsh fzf zoxide ripgrep fd-find direnv tmux neovim git-delta zsh-autosuggestions zsh-syntax-highlighting curl eza bat
  command -v starship >/dev/null || curl -sS https://starship.rs/install.sh | sh -s -- -y
  command -v atuin >/dev/null || curl -sS https://setup.atuin.sh | sh
{{ end -}}
fi
{{ end -}}
```

(darwin branch unchanged — desktop Mac uses `brew bundle`.)

- [ ] **Step 2: Gate the TPM clone on `.heavy`**

In `run_once_before_15-install-tpm.sh.tmpl`, wrap the clone body so `server-ops` never clones TPM. Replace the file body with:

```
#!/bin/sh
set -eu
{{ if and (ne .chezmoi.os "windows") .heavy -}}
# Install TPM (tmux plugin manager) — Homebrew has no tpm formula, so clone it.
# The tmux.conf bootstrap block installs the actual plugins on first launch.
# Gated on .heavy: server-ops runs tmux without plugins (no network dep).
TPM_DIR="${HOME}/.config/tmux/plugins/tpm"
if [ ! -d "$TPM_DIR" ]; then
  git clone --depth 1 https://github.com/tmux-plugins/tpm "$TPM_DIR"
fi
{{ end -}}
```

- [ ] **Step 3: Verify rendered scripts per profile**

```sh
for p in desktop server-dev server-ops; do
  SBX=$(mk_sbx "$p" false)
  echo "== packages $p =="
  HOME="$SBX" chezmoi execute-template --source="$PWD" \
    < run_once_before_10-install-packages.sh.tmpl | grep -E 'apt-get install|atuin' || true
  echo "== tpm $p =="
  HOME="$SBX" chezmoi execute-template --source="$PWD" \
    < run_once_before_15-install-tpm.sh.tmpl | grep -c 'git clone' || true
done
```

Expected: server-ops apt line has `zsh tmux fzf zoxide eza bat neovim` and **no** `git-delta`/`atuin`; server-dev has `git-delta` and **no** `atuin`; desktop has `atuin`. TPM `git clone` count: `1`, `1`, `0`.

Note: on this darwin host `chezmoi execute-template` renders the `darwin` branch unless you point it at a profile; the grep above still works because the Linux strings only appear for Linux. To force the Linux branch for inspection, the assertion is rendering-only — acceptable to spot-check the template source if the host short-circuits to darwin.

- [ ] **Step 4: Commit**

```sh
git add run_once_before_10-install-packages.sh.tmpl run_once_before_15-install-tpm.sh.tmpl
git commit -m "feat(packages): branch install list and TPM clone by profile"
```

---

## Task 4: Wrap the tmux TPM block on `.heavy`

**Files:**
- Rename: `dot_config/tmux/tmux.conf` → `dot_config/tmux/tmux.conf.tmpl`
- Modify: the renamed file's TPM block (current lines 37-56)

- [ ] **Step 1: Rename with git**

```sh
git mv dot_config/tmux/tmux.conf dot_config/tmux/tmux.conf.tmpl
```

- [ ] **Step 2: Wrap the plugin block**

Wrap everything from the `# ── Plugins (TPM) ──` comment through the final `run '…/tpm'` line in `{{ if .heavy }} … {{ end }}`. The block becomes:

```
{{ if .heavy }}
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
{{ end }}
```

Everything above line 37 (keybindings, OS-guarded imports, statusline/utility sources) is untouched — those have zero network deps and ship on all profiles.

- [ ] **Step 3: Verify TPM present on heavy, absent on server-ops**

```sh
SBX=$(mk_sbx desktop true)
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/tmux/tmux.conf" | grep -c 'tpm'   # >0
SBX=$(mk_sbx server-ops false)
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/tmux/tmux.conf" | grep -c 'tpm'   # 0
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/tmux/tmux.conf" | grep -c 'select-pane'  # >0 (keybinds survive)
```

Expected: heavy `>0`, server-ops `0` for tpm, `>0` for keybinds.

- [ ] **Step 4: Commit**

```sh
git add dot_config/tmux/tmux.conf.tmpl
git commit -m "feat(tmux): gate TPM plugin block on profile heavy bool"
```

---

## Task 5: Minimal nvim for `server-ops`

**Files:**
- Rename: `dot_config/nvim/init.lua` → `dot_config/nvim/init.lua.tmpl`
- Modify: `.chezmoiignore`

- [ ] **Step 1: Rename init.lua to a template**

```sh
git mv dot_config/nvim/init.lua dot_config/nvim/init.lua.tmpl
```

- [ ] **Step 2: Branch the bootstrap**

Replace the file contents with:

```
{{ if eq .profile "server-ops" -}}
-- Minimal Neovim (server-ops profile): no plugin manager, no LSP/Mason.
-- Loads only the hand-written config modules + a built-in colorscheme.
-- lua/plugins/** and lazy-lock.json are excluded via .chezmoiignore for this profile.
require("config.options")
require("config.keymaps")
require("config.autocmds")

vim.opt.termguicolors = true -- terminal is already Catppuccin Mocha
pcall(vim.cmd.colorscheme, "habamax") -- built-in dark scheme; pcall = never error on a bare box
{{- else -}}
-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")
{{- end }}
```

`config.options` / `config.autocmds` are empty stubs (no `lazyvim.*` requires — audited). `config.keymaps` lines 24/27 (`vim.lsp.buf.rename`, `Neotree`) bind without error; they only fail when *invoked* with no LSP/Neo-tree, which is acceptable on server-ops.

- [ ] **Step 3: Exclude plugins + lockfile on server-ops**

In `.chezmoiignore`, add a profile-gated block. Insert after the existing `.config/zsh/90-local.zsh` line (or anywhere among the unconditional entries):

```
{{ if eq .profile "server-ops" }}
.config/nvim/lua/plugins/**
.config/nvim/lazy-lock.json
{{ end }}
```

- [ ] **Step 4: Verify file set + render per profile**

```sh
# desktop: full tree, init loads config.lazy, plugins managed
SBX=$(mk_sbx desktop true)
HOME="$SBX" chezmoi managed --source="$PWD" | grep -c 'nvim/lua/plugins'        # >0
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/nvim/init.lua" | grep -c 'config.lazy'  # 1

# server-ops: no plugins/, no lazy-lock, init is minimal
SBX=$(mk_sbx server-ops false)
HOME="$SBX" chezmoi managed --source="$PWD" | grep -c 'nvim/lua/plugins'        # 0
HOME="$SBX" chezmoi managed --source="$PWD" | grep -c 'nvim/lazy-lock.json'     # 0
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/nvim/init.lua" | grep -c 'config.lazy'  # 0
HOME="$SBX" chezmoi cat --source="$PWD" "$SBX/.config/nvim/init.lua" | grep -c 'habamax'      # 1
HOME="$SBX" chezmoi managed --source="$PWD" | grep -c 'nvim/lua/config/keymaps.lua'  # 1 (config kept)
```

Expected: desktop `>0`,`1`; server-ops `0`,`0`,`0`,`1`,`1`.

- [ ] **Step 5: Commit**

```sh
git add dot_config/nvim/init.lua.tmpl .chezmoiignore
git commit -m "feat(nvim): minimal templated init + exclude plugins on server-ops"
```

---

## Task 6: Managed bash fallback

**Files:**
- Create: `dot_bashrc.tmpl`

- [ ] **Step 1: Write the bash fallback**

Applies on all profiles (harmless where zsh is the login shell). Mirrors the guarded aliases from `40-aliases.zsh` and the tool inits from `60-tools.zsh`, but for bash.

```
# Managed by chezmoi — bash fallback for zsh-less boxes. Harmless under zsh login.
# Interactive guard: do nothing in non-interactive shells.
case $- in *i*) ;; *) return ;; esac

# History sanity
HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth
shopt -s histappend checkwinsize

# Aliases (guarded; eza falls back to ls)
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --group-directories-first --icons=auto'
  alias l='eza -lah --git --group-directories-first --icons=auto'
  alias ll='eza -lh --git --group-directories-first --icons=auto'
  alias la='eza -lAh --git --group-directories-first --icons=auto'
else
  alias l='ls -lah'; alias ll='ls -lh'; alias la='ls -lAh'
fi
alias md='mkdir -p'
alias grep='grep --color=auto'

# bat as man pager if present (batcat covers Debian/Ubuntu)
BAT=$(command -v bat 2>/dev/null || command -v batcat 2>/dev/null)
if [ -n "$BAT" ]; then
  export MANPAGER="sh -c 'col -bx | $BAT -l man -p'" MANROFFOPT="-c"
  export BAT_THEME="${BAT_THEME:-ansi}"
fi

# Tool inits if present
command -v fzf    >/dev/null 2>&1 && eval "$(fzf --bash)"
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook bash)"

# Prompt: starship if available, else a minimal informative PS1
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
else
  PS1='\[\e[32m\]\u@\h\[\e[0m\]:\[\e[34m\]\w\[\e[0m\]\$ '
fi
```

- [ ] **Step 2: Verify it renders and applies on every profile**

```sh
for p in desktop server-dev server-ops; do
  SBX=$(mk_sbx "$p" false)
  HOME="$SBX" chezmoi apply --exclude=scripts --source="$PWD" "$SBX/.bashrc"
  echo "== $p =="; grep -c 'starship init bash' "$SBX/.bashrc"   # 1 each
done
```

Expected: `1` for each profile; `~/.bashrc` exists in each sandbox.

- [ ] **Step 3: Commit**

```sh
git add dot_bashrc.tmpl
git commit -m "feat(shell): add managed bash fallback for zsh-less boxes"
```

---

## Task 7: Ephemeral bootstrap script (repo asset, never applied)

**Files:**
- Create: `scripts/headless-bootstrap.sh`
- Modify: `.chezmoiignore` (exclude `scripts/**`)
- Modify: `README.md` (document the one-liner)

- [ ] **Step 1: Write the standalone bootstrap**

POSIX `sh`, `set -eu`, idempotent via a sentinel marker, no installs, no git clone.

```sh
#!/bin/sh
# headless-bootstrap.sh — drop a sane ~/.bashrc into a throwaway container.
# Usage: curl -fsSL <raw-url>/scripts/headless-bootstrap.sh | sh
# No installs, no git clone. Idempotent: re-running appends nothing new.
set -eu

MARKER="# >>> headless-bootstrap >>>"
END_MARKER="# <<< headless-bootstrap <<<"
RC="${HOME}/.bashrc"

if [ -f "$RC" ] && grep -qF "$MARKER" "$RC"; then
  echo "headless-bootstrap: already present in $RC — nothing to do."
  exit 0
fi

cat >> "$RC" <<'EOF'
# >>> headless-bootstrap >>>
case $- in *i*) ;; *) return ;; esac
HISTSIZE=10000; HISTFILESIZE=20000; HISTCONTROL=ignoreboth
shopt -s histappend checkwinsize 2>/dev/null || true
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --group-directories-first --icons=auto'
  alias l='eza -lah --git --icons=auto'; alias ll='eza -lh --git --icons=auto'
else
  alias l='ls -lah'; alias ll='ls -lh'; alias la='ls -lAh'
fi
alias md='mkdir -p'; alias grep='grep --color=auto'; alias ..='cd ..'
command -v fzf    >/dev/null 2>&1 && eval "$(fzf --bash)" 2>/dev/null || true
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
else
  PS1='\[\e[32m\]\u@\h\[\e[0m\]:\[\e[34m\]\w\[\e[0m\]\$ '
fi
# <<< headless-bootstrap <<<
EOF

echo "headless-bootstrap: wrote shell setup to $RC. Open a new shell or 'source $RC'."
```

- [ ] **Step 2: Exclude `scripts/**` from apply**

In `.chezmoiignore`, add `scripts/**` to the unconditional entries (next to `Brewfile` / `docs/**`):

```
scripts/**
```

- [ ] **Step 3: Make it executable**

```sh
chmod +x scripts/headless-bootstrap.sh
```

- [ ] **Step 4: Document in README**

Add a short subsection (under the bootstrap / "Other machines" area of `README.md`) describing the ephemeral one-liner:

```markdown
### Ephemeral containers (no chezmoi)

For a throwaway `docker run` / `kubectl exec` / CI debug shell — bash, often root —
skip the full clone and drop a sane `~/.bashrc`:

```sh
curl -fsSL https://raw.githubusercontent.com/titouanlebocq/dotfiles/main/scripts/headless-bootstrap.sh | sh
```

No installs, no git clone, idempotent (re-running appends nothing). For persistent
boxes, use chezmoi with `profile = server-dev` or `server-ops` instead.
```

- [ ] **Step 5: Verify scripts/** is not managed, then run the bootstrap idempotency check**

```sh
# never applied
SBX=$(mk_sbx desktop true)
HOME="$SBX" chezmoi managed --source="$PWD" | grep -c 'scripts/'   # 0

# ephemeral idempotency against a scratch HOME
SCRATCH=$(mktemp -d)
HOME="$SCRATCH" sh scripts/headless-bootstrap.sh
grep -c '>>> headless-bootstrap >>>' "$SCRATCH/.bashrc"   # 1
HOME="$SCRATCH" sh scripts/headless-bootstrap.sh           # prints "already present"
grep -c '>>> headless-bootstrap >>>' "$SCRATCH/.bashrc"   # still 1
```

Expected: `0`; then `1`; then `1` (no duplicate block).

- [ ] **Step 6: Commit**

```sh
git add scripts/headless-bootstrap.sh .chezmoiignore README.md
git commit -m "feat(headless): add ephemeral bootstrap script + README one-liner"
```

---

## Task 8: Full per-profile idempotency sweep

No new files — this is the acceptance gate covering the spec's verification matrix.

- [ ] **Step 1: For each profile, apply the managed `.config` + dotfiles twice and assert empty status**

```sh
for p in desktop server-dev server-ops; do
  [ "$p" = desktop ] && S=true || S=false
  SBX=$(mk_sbx "$p" "$S")
  # pre-create dirs a run_once would clone into, keep apply offline
  mkdir -p "$SBX/.config/tmux/plugins/tpm"
  echo "===== $p ====="
  HOME="$SBX" chezmoi apply  --exclude=scripts --source="$PWD"
  HOME="$SBX" chezmoi apply  --exclude=scripts --source="$PWD"      # 2nd = no-op
  HOME="$SBX" chezmoi status --exclude=scripts --source="$PWD"      # empty = idempotent
  echo "status rc above; empty output == clean"
done
```

Expected: second apply prints nothing, `status` prints nothing for all three profiles.

- [ ] **Step 2: Assert the server-ops negative invariants**

```sh
SBX=$(mk_sbx server-ops false)
HOME="$SBX" chezmoi apply --exclude=scripts --source="$PWD"
test ! -e "$SBX/.config/nvim/lua/plugins"          && echo "OK no nvim plugins"
test ! -e "$SBX/.config/nvim/lazy-lock.json"       && echo "OK no lazy-lock"
grep -qv 'tpm' "$SBX/.config/tmux/tmux.conf"       && ! grep -q 'tpm' "$SBX/.config/tmux/tmux.conf" && echo "OK no TPM"
! grep -q 'delta' "$SBX/.gitconfig"                && echo "OK no delta"
test -f "$SBX/.bashrc"                             && echo "OK bashrc present"
```

Expected: all five `OK` lines.

- [ ] **Step 3: Final commit (only if any tracked deliverable changed during the sweep)**

The sweep is read-only; if everything is already committed from Tasks 1-7 there is nothing to add. Confirm:

```sh
git status --porcelain    # expected: empty
```

---

## Self-Review

**Spec coverage:**
- chezmoi data var + bools → Task 1. ✓
- Packages by profile → Task 3. ✓
- Minimal nvim (init.lua.tmpl + .chezmoiignore plugins/lazy-lock) → Task 5. ✓
- Audit options/autocmds for lazyvim requires → done pre-plan (both empty); keymaps:24,27 ship as-is, noted in Task 5. ✓
- git delta gating → Task 2. ✓
- tmux TPM gating (conf → conf.tmpl) → Task 4; TPM clone run_once gated → Task 3 Step 2. ✓
- dot_bashrc.tmpl fallback → Task 6. ✓
- scripts/headless-bootstrap.sh + scripts/** ignore → Task 7. ✓
- README one-liner → Task 7 Step 4. ✓
- Per-profile sandbox verification + idempotency → each task's verify step + Task 8. ✓
- Ephemeral bootstrap idempotency → Task 7 Step 5. ✓

**Out of scope (left untouched, by design):** Ghostty (Spec 2), Catppuccin theme threading (Spec 1), `.sign`/signing logic (existing mechanism; server profiles answer/seed `sign=false`).

**Placeholder scan:** none — every code/template block is complete.

**Type/name consistency:** `delta`/`heavy` bool names match across `.chezmoi.toml.tmpl`, `dot_gitconfig.tmpl`, `tmux.conf.tmpl`, and the run_once TPM script. `profile` string compared with the same three literals everywhere. Sentinel marker `# >>> headless-bootstrap >>>` identical in script write + idempotency grep.
