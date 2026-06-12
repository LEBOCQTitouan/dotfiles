# Spec 3 — Headless profiles (server-dev / server-ops / ephemeral)

**Status:** design, ready for plan
**Recommended order:** last of the three (introduces the `profile` data var the
others gate on). Independent enough to land first if needed.

## Problem

The repo assumes a full macOS desktop. Away from the Mac there are three other
contexts, each wanting a different amount of config:

1. **Persistent dev box** — a cloud/Linux box you actually code on. Wants most of the
   desktop setup *minus* GUI/secret stuff.
2. **Persistent ops box** — a server you operate but don't code on. Wants slim shell
   ergonomics + tmux + muscle-memory keybindings, **no** dev scaffolding.
3. **Ephemeral container** — `docker run`, `kubectl exec`, CI debug shell. Throwaway,
   often **bash + root**. Cloning a dotfiles repo is overkill.

Several configs have **hidden desktop dependencies** that break on a bare box:

- `dot_gitconfig.tmpl:10,12,13` hardcode `pager = delta` + delta blocks → git errors
  when delta isn't installed.
- `tmux.conf:37-56` clone TPM + resurrect/continuum via `git clone` on first launch →
  network dependency, unwanted on ops.
- nvim is full LazyVim (~100 plugins, Mason LSP, treesitter compiles) → the single
  heaviest thing to drop on a non-dev box.

## Decision

Introduce a `profile` chezmoi data var with three chezmoi-managed values plus a
fourth, non-chezmoi ephemeral path:

| Profile | Where | Shell | nvim | tmux | git | secrets/GUI |
| --- | --- | --- | --- | --- | --- | --- |
| `desktop` | the Mac (default) | zsh full | full LazyVim | TPM + resurrect | delta + signing | 1Password, Ghostty, atuin |
| `server-dev` | persistent dev box | zsh full | full LazyVim | TPM + resurrect | delta, no signing | none |
| `server-ops` | persistent ops box | zsh core + **bash fallback** | **minimal nvim** | keybinds + statusline, **no TPM** | plain, no delta/signing | none |
| *ephemeral* | containers | bash one-shot | — | — | — | — |

Derive helper bools from `profile` in `.chezmoi.toml.tmpl` to keep templates readable:
`delta = (profile != server-ops)`, `heavy = (profile == desktop || server-dev)`.

## Gating by area

### chezmoi data (`.chezmoi.toml.tmpl`)
Add `profile = promptStringOnce . "profile" "Profile (desktop|server-dev|server-ops)" "desktop"`.
Derive `delta`/`heavy` bools. `sign` already defaults true → set/keep false for server
profiles. Document valid values; treat unknown as `desktop`.

### Packages (`run_once_before_10-install-packages.sh.tmpl`)
Branch the install list by profile:
- **desktop:** current full list + `ghostty` (Spec 2).
- **server-dev:** `zsh tmux fzf zoxide ripgrep fd eza bat starship neovim git-delta`
  (no 1password-cli, no Ghostty).
- **server-ops:** `zsh tmux fzf zoxide eza bat starship neovim` (no delta, no 1password,
  no language tooling).

### nvim — minimal profile for `server-ops`
- desktop/server-dev: full LazyVim tree (unchanged).
- server-ops: ship a **different** `init.lua` that loads only
  `config/options.lua`, `config/keymaps.lua`, `config/autocmds.lua` + the Catppuccin
  colorscheme — **no** lazy bootstrap, **no** `lua/plugins/**`, **no** LSP/Mason.
  - Mechanism: convert `init.lua` → `init.lua.tmpl` branching on `profile`; in
    `.chezmoiignore` exclude `dot_config/nvim/lua/plugins/**` and `lazy-lock.json` when
    `profile == server-ops`.
  - **Audit note:** `keymaps.lua:24` (`vim.lsp.buf.rename`) and `:27` (`Neotree`) bind
    cleanly but error only *when invoked* with no LSP/Neo-tree present. Acceptable to
    ship as-is; optionally guard them. Confirm `options.lua`/`autocmds.lua` don't
    `require("lazyvim.*")` during the plan.
  - Catppuccin without a plugin manager: either vendor the colorscheme or fall back to
    a built-in dark scheme + `termguicolors` (terminal already Mocha). Decide in plan.

### git (`dot_gitconfig.tmpl`)
Gate `[core] pager = delta`, `[interactive] diffFilter`, and the `[delta]` block (incl.
Spec 1's colors) behind `{{ if .delta }}`. server-ops renders plain: identity, aliases,
sane defaults (`autocrlf`, `excludesfile`, `zdiff3`, `defaultBranch`), no delta, no
signing. Signing already gated by `.sign`.

### tmux (`tmux.conf` → `tmux.conf.tmpl`)
Wrap the TPM plugin block (`:37-56`) in `{{ if .heavy }}`. server-ops gets keybindings
+ statusline + utility with **zero network deps**. resurrect/continuum become an
opt-in note for ops (nice for reboot-restore, but needs a clone). Keep the project's
in-file `if-shell` OS guards untouched.

### Shell / bash fallback
zsh modules already degrade via `command -v` guards — no change needed. Add a managed
**bash fallback** so zsh-less boxes still land in a sane shell:
- New `dot_bashrc.tmpl`: history sanity, prompt (starship if present else a minimal
  `PS1`), the guarded aliases from `40-aliases.zsh`, `fzf`/`zoxide` init if present.
  Apply on all profiles (harmless where zsh is the login shell).
- `90-local.zsh` unmanaged override stays as-is.

### Ephemeral bootstrap (outside chezmoi)
A standalone script committed under a `.chezmoiignore`-excluded path (e.g.
`docs/`-style, never applied), curl-piped into a container:
```sh
curl -fsSL <raw-url>/scripts/headless-bootstrap.sh | sh
```
- Drops/append-guards a `~/.bashrc` with: prompt, history, ~6 guarded aliases, optional
  `fzf`/`zoxide` init **if already present**. **No installs, no git clone.**
- POSIX `sh`, `set -eu`, <100 lines, idempotent (guard against double-append with a
  sentinel marker). Target: bash, root, throwaway.
- Document the one-liner in `README.md`.

## chezmoi mechanics summary

- Files becoming templates: `tmux.conf`, `nvim/init.lua` (+ new `dot_bashrc.tmpl`).
- `.chezmoiignore` additions (all conditioned on `profile`): `nvim/lua/plugins/**` and
  `nvim/lazy-lock.json` on `server-ops`; Ghostty config off-`desktop` (Spec 2);
  **`scripts/**`** (so the bootstrap script ships as a repo asset, never applied to `~`).
- New non-applied asset: `scripts/headless-bootstrap.sh`.

## Verification (sandbox HOME, per profile)

For each `profile` value, seed `chezmoi.toml` `[data] profile = "<value>"` then:
```sh
HOME="$SBX" chezmoi managed --source="$PWD"                 # expected file set
HOME="$SBX" chezmoi apply   --source="$PWD" "$SBX/.config"  # applies clean
HOME="$SBX" chezmoi status  --source="$PWD" "$SBX/.config"  # empty = idempotent
```
Assertions:
- **server-ops:** no `~/.config/nvim/lua/plugins/`, no TPM block in `tmux.conf`, git
  config has no `delta`/signing; `~/.bashrc` present.
- **server-dev:** LazyVim present, delta present, no signing, no Ghostty.
- **desktop:** unchanged from today + Ghostty.
- **Ephemeral:** run `headless-bootstrap.sh` against a scratch `HOME`; verify `.bashrc`
  contents; re-run → no duplicate block (idempotent).

## Non-goals

- No language toolchains / LSP on any server profile.
- No atuin sync, no 1Password, no Ghostty on servers.
- No auto-detection of profile (explicit prompt; unknown → desktop).
