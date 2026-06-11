# Modern CLI tooling (eza / bat / fzf-tab / atuin) — Design

Owner: LBQT (titouanlebocq). Status: approved 2026-06-12.

Adds four modern CLI tools to the chezmoi-managed zsh config, building on the
v1 dotfiles design (`2026-06-11-dotfiles-chezmoi-design.md`), which listed
eza/bat/atuin as explicitly out of scope for v1. This is that v2 increment,
plus `fzf-tab`. Every tool is guarded so a missing binary falls back to current
behavior with no errors.

## Goals / acceptance criteria

- `zsh -i -c exit` cold start stays under ~180 ms on the M-series Mac (baseline
  ~60–70 ms; atuin's init is the only material cost).
- `fzf-tab` loads **after** compinit (module 20) and **before** zsh-autosuggestions
  and zsh-syntax-highlighting; **zsh-syntax-highlighting remains the last sourced
  line** in `30-plugins.zsh.tmpl`.
- Inside `60-tools.zsh`, **atuin initializes after fzf** so atuin's `Ctrl-R` and
  `Up-arrow` bindings win over fzf's `Ctrl-R` (fzf keeps `Ctrl-T` / `Alt-C`).
- Every tool guarded: with the binary absent, the config sources cleanly and the
  pre-existing behavior is preserved (no new errors, no lost functionality).
- `cat` stays native; bat is wired only as `MANPAGER` + completion preview, with
  an overridable `BAT_THEME`.
- eza replaces `ls` and the `l`/`ll`/`la` aliases and adds `lt` (tree); when eza
  is absent the current `ls -lah`-style aliases are restored.
- Bootstrap installs all four on darwin (Homebrew); Linux/apt installs what it
  packages, with documented caveats.
- Verified in an isolated sandbox `HOME`/`ZDOTDIR` — the real `~` is never touched.

## Decisions (2026-06-12)

1. **bat / `cat`** — `cat` stays native (no surprise paging in pipes/scripts).
   bat is the `MANPAGER` and the `cd` completion preview pager. `BAT_THEME`
   defaults to `ansi` (terminal-honest, portable) and is overridable in the
   unmanaged `90-local.zsh`.
2. **eza / `ls`** — eza replaces bare `ls`, `l`, `ll`, `la`, and adds `lt`
   (`--tree --level=2`), all with `--group-directories-first --icons=auto` and
   `--git` on the long forms. Guarded; `else` branch is today's `ls` aliases.
3. **atuin** — full default bindings (`Ctrl-R` + `Up-arrow` open the atuin search
   TUI). The existing zsh history options in `00-options.zsh` are left untouched;
   atuin coexists with the `$HISTFILE` it imports from. No `--disable-up-arrow`.
4. **fzf-tab source** — from Homebrew core (`brew install fzf-tab`), sourced from
   `$PLUG/fzf-tab/fzf-tab.zsh` behind a `[[ -r ... ]]` guard. Not packaged on
   Debian/apt, so on Linux the guard simply skips it.

## Load order (the critical part)

Modules are sourced by the `~/.config/zsh/*.zsh` glob in lexical order:
`00 → 10 → 20 → 30 → 40 → 50 → 60 → 70`. The ordering constraints:

- `fzf-tab` needs compinit (module 20) done first, and must precede the two
  widget-wrapping plugins (autosuggestions, syntax-highlighting). It therefore
  goes inside `30-plugins.zsh.tmpl`, between `fpath+=` and the autosuggestions
  line. syntax-highlighting stays the final line of that module.
- fzf (module 60) and atuin (module 60) bind their own ZLE widgets but do not
  redefine the buffer-editing widgets that zsh-syntax-highlighting wraps, so
  sourcing them after syntax-highlighting (@30) does not break highlighting.
- Within `60-tools.zsh` the order is `fzf → zoxide → direnv → atuin`. atuin is
  last so its `Ctrl-R` / `Up-arrow` bindings override fzf's `Ctrl-R`.

## File-by-file changes

### `dot_config/zsh/30-plugins.zsh.tmpl`

After `fpath+="$PLUG/zsh-completions"`, before the autosuggestions source:

```zsh
if [[ -r "$PLUG/fzf-tab/fzf-tab.zsh" ]]; then
  source "$PLUG/fzf-tab/fzf-tab.zsh"
  zstyle ':completion:*' menu no                       # fzf-tab supersedes zsh's menu
  zstyle ':fzf-tab:complete:cd:*' fzf-preview \
    'eza -1 --color=always --icons=auto $realpath 2>/dev/null || ls -1 $realpath'
fi
```

`menu no` is gated *inside* the guard, so without fzf-tab the `menu select`
zstyle from `20-completion.zsh` still applies. The autosuggestions and
syntax-highlighting source lines are unchanged (they are guaranteed present by
bootstrap; guarding them is out of scope for this increment).

### `dot_config/zsh/40-aliases.zsh`

Replace `alias l='ls -lah' ll='ls -lh' la='ls -lAh'` with:

```zsh
if command -v eza >/dev/null; then
  alias ls='eza --group-directories-first --icons=auto'
  alias l='eza -lah --git --group-directories-first --icons=auto'
  alias ll='eza -lh --git --group-directories-first --icons=auto'
  alias la='eza -lAh --git --group-directories-first --icons=auto'
  alias lt='eza --tree --level=2 --group-directories-first --icons=auto'
else
  alias l='ls -lah' ll='ls -lh' la='ls -lAh'
fi
```

`cargot`, `cs`, `lclaude`, `md`, `grep` aliases unchanged.

### `dot_config/zsh/60-tools.zsh`

Append after the existing fzf/zoxide/direnv lines:

```zsh
command -v atuin >/dev/null && eval "$(atuin init zsh)"   # after fzf: atuin owns Ctrl-R + Up
BAT=$(command -v bat 2>/dev/null || command -v batcat 2>/dev/null)
if [[ -n $BAT ]]; then
  export MANPAGER="sh -c 'col -bx | $BAT -l man -p'" MANROFFOPT="-c"
  export BAT_THEME="${BAT_THEME:-ansi}"                   # overridable in 90-local.zsh
fi
```

The `batcat` fallback covers Debian/Ubuntu, where the binary is renamed.

### `run_once_before_10-install-packages.sh.tmpl`

- darwin brew line gains: `eza bat fzf-tab atuin`.
- linux/apt line gains: `eza bat` (where packaged); atuin installed via its
  official installer if missing (mirrors the starship fallback already present).
  fzf-tab is not packaged on apt — the runtime guard handles its absence.

## Caveats / out of scope

- Linux is best-effort: `eza`/`bat` need recent apt (`bat` ships as `batcat`,
  handled by the runtime fallback); `fzf-tab` is unavailable via apt; atuin comes
  from its installer script. The Mac path is the verified, first-class one.
- No `FZF_CTRL_T_OPTS` bat-preview, no atuin sync/login, no theme files — YAGNI.
- No change to `00-options.zsh` history settings, `20-completion.zsh` (beyond the
  guarded `menu no`), or the autosuggestions/highlighting source lines.
- Commit signing (`{{ if .sign }}`, `signingkey`, op-ssh-sign) is **not** part of
  this increment — unrelated feature, its own future spec.

## Verification (sandbox, real `~` untouched)

1. `brew install eza bat fzf-tab atuin` (system prefix, not `$HOME`).
2. Render the darwin branch of the two `.tmpl` modules into a temp `ZDOTDIR`;
   copy the plain `.zsh` modules verbatim. Point `HOME`/`ZDOTDIR` at the temp dir.
3. Assert load order by sourcing and checking: fzf-tab loaded, `Ctrl-R` bound to
   atuin's widget, syntax-highlighting active.
4. Time `HOME=<tmp> ZDOTDIR=<tmp> zsh -i -c exit` over several runs; confirm the
   median stays under ~180 ms.
5. Re-run with the four binaries masked off `PATH` to confirm graceful fallback
   (no errors, `ls` aliases revert).
