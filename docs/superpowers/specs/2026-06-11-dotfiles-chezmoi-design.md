# Dotfiles (chezmoi) — Design

Owner: LBQT (titouanlebocq). Status: approved 2026-06-11.

A single chezmoi-managed dotfiles repo, portable across macOS (Apple Silicon,
primary), Linux, WSL2, and native Windows (PowerShell layer). No frameworks,
minimal dependencies, every line chosen, machine divergence via templates,
secrets via 1Password. This document is the authoritative design; it folds the
original implementation spec together with the reconciliation decisions taken
after auditing the live machine.

## Goals / acceptance criteria

- `zsh -i -c exit` cold start < 150 ms on the M-series Mac.
- Zero references to oh-my-zsh, antigen, spaceship, robbyrussell in managed files.
- `alias` output ≤ ~15 lines.
- starship prompt active in zsh (mac/linux) AND PowerShell (windows).
- sccache env present in non-interactive shells (`zsh -c 'echo $RUSTC_WRAPPER'` → `sccache`).
- `chezmoi apply` idempotent (second run = no changes).
- No secrets, no `gh/hosts.yml`, no ssh keys in repo history.
- Fresh-machine bootstrap works end-to-end from the README one-liner.
- `work=true` renders gitconfig includeIf + ssh work hosts; `work=false` renders neither.

## Reconciliation decisions (audit 2026-06-11)

These resolve gaps between the original spec and the live machine. All approved.

1. **GitHub user casing** — remote is `github.com/LEBOCQTitouan/dotfiles`. README/
   bootstrap one-liner use `LEBOCQTitouan`. Git `user.name` stays `titouanlebocq`.
2. **SSH config** — live `~/.ssh/config` only `Include ~/.ssh/conductor_config`
   (a Conductor artifact, not user config). Do NOT port it. Ship
   `private_dot_ssh/config.tmpl` as a near-empty template carrying only the
   `{{ if .work }}` hook.
3. **git ignore** — consolidate the two redundant files (`~/.gitignore_global`
   referenced by `excludesfile`, and XDG `~/.config/git/ignore`) into one managed
   `dot_gitignore_global`. Union of entries, junk self-path line removed. Drop
   `~/.config/git/ignore`.
4. **tmux** — port all four live files (`tmux.conf`, `macos.conf`,
   `statusline.conf`, `utility.conf`) as-is. `tmux.conf` already guards macOS via
   `if-shell "uname -s | grep -q Darwin"`, so no template needed.
5. **nvim** — port the LazyVim working tree as-is (78 files), dropping the nested
   `.git`. chezmoiexternal deferred to v2.
6. **`lclaude` alias** — include it (it is real config per spec §0, just absent
   from the current `.zshrc`).
7. **`90-local.zsh`** — in-glob, unmanaged, gitignored. The `*.zsh` glob already
   sources it; drop the explicit second `source` line. Document purpose in README.
8. **chezmoi install** — not present locally; bootstrap installs it. For the first
   local-source apply on this Mac, `brew install chezmoi` first.
9. **plugins** — zsh-autosuggestions and zsh-syntax-highlighting are not installed
   locally; the `run_once_before` brew step installs them. Interactive verification
   happens after that step runs.

## Repo layout (chezmoi source state)

```
dotfiles/                              # github.com/LEBOCQTitouan/dotfiles
├── .chezmoi.toml.tmpl                 # machine prompts (work, email)
├── .chezmoiignore                     # OS-conditional ignores
├── README.md                          # bootstrap one-liner + repo map
├── dot_zshenv                         # sccache vars (verbatim)
├── dot_zprofile.tmpl                  # brew shellenv, darwin-only
├── dot_zshrc                          # source modules (3 lines)
├── dot_config/
│   ├── zsh/
│   │   ├── 00-options.zsh
│   │   ├── 10-env.zsh.tmpl
│   │   ├── 20-completion.zsh
│   │   ├── 30-plugins.zsh.tmpl
│   │   ├── 40-aliases.zsh
│   │   ├── 50-functions.zsh
│   │   ├── 60-tools.zsh
│   │   └── 70-prompt.zsh
│   ├── starship.toml
│   ├── tmux/{tmux.conf,macos.conf,statusline.conf,utility.conf}
│   ├── nvim/                          # LazyVim tree, no nested .git
│   └── gh/config.yml                  # NEVER hosts.yml
├── dot_gitconfig.tmpl                 # email/name templated; work includeIf
├── dot_gitignore_global               # consolidated global ignore
├── private_dot_ssh/config.tmpl        # work hosts behind {{ if .work }}
├── run_once_before_10-install-packages.sh.tmpl
├── run_once_before_10-install-packages.ps1.tmpl   # windows, winget
├── run_once_after_20-post-setup.sh.tmpl
└── windows/
    ├── Documents/PowerShell/Microsoft.PowerShell_profile.ps1
    └── AppData/.../Windows Terminal settings.json  # exact path resolved at impl
```

Locked: ONE repo (modularity = directories). chezmoi over stow/bare-repo (native
Windows, OS templating, 1Password, one-command bootstrap). No zsh plugin manager —
plugins come from the OS package manager.

## chezmoi data & ignores

`.chezmoi.toml.tmpl` prompts on init: `work` (bool, "Is this a work machine (EDF)"),
`email` (string, default `lebocq.titouan@gmail.com`). Sets `data.work`, `data.email`,
`data.name = "titouanlebocq"`, and `[onepassword] prompt = true`.

`.chezmoiignore`: ignore `windows/**` off Windows; ignore the zsh/zprofile/zshenv +
`.config/zsh/**` on Windows; always ignore `README.md`. Also ignore
`.config/zsh/90-local.zsh` (machine-local, unmanaged) so a present local file is
never pulled into source state.

Work-machine specifics (EDF proxy, certs, Ivanti) are NOT in v1. The `work` flag
exists only so gitconfig and ssh templates can branch, and so v2 can add proxy env
in `10-env.zsh.tmpl` behind `{{ if .work }}`. Keep the hook, don't build the feature.

## zsh modules

- `dot_zshrc`: `for f in ~/.config/zsh/*.zsh; do source "$f"; done`.
- `00-options.zsh`: AUTO_CD, EXTENDED_GLOB, GLOB_DOTS, INTERACTIVE_COMMENTS; history
  opts (HIST_IGNORE_ALL_DUPS, HIST_REDUCE_BLANKS, SHARE_HISTORY, INC_APPEND_HISTORY,
  HIST_IGNORE_SPACE); HISTFILE/HISTSIZE/SAVEHIST=100000; `bindkey -e`.
- `10-env.zsh.tmpl`: EDITOR/VISUAL=nvim; PATH prepend `~/.cargo/bin:~/.local/bin`;
  source `~/.cargo/env` and `~/.local/bin/env` if present; `{{ if .work }}` proxy hook.
- `20-completion.zsh`: cached compinit (daily refresh via `.zcompdump` mtime check);
  `menu select`; case-insensitive matcher.
- `30-plugins.zsh.tmpl`: set `PLUG` to `$HOMEBREW_PREFIX/share` (darwin) or
  `/usr/share` (linux); `fpath+` completions; source autosuggestions then
  syntax-highlighting LAST.
- `40-aliases.zsh`: `cargot`, `cs`, `lclaude`, `l`/`ll`/`la`, `md`, `grep --color=auto`.
- `50-functions.zsh`: header comment only, empty.
- `60-tools.zsh`: conditional init of fzf (`fzf --zsh`), zoxide, direnv.
- `70-prompt.zsh`: `eval "$(starship init zsh)"`.
- `dot_zprofile.tmpl`: brew shellenv, darwin-guarded.
- `dot_zshenv`: sccache vars verbatim (`RUSTC_WRAPPER=sccache`, `SCCACHE_CACHE_SIZE=20G`).

## git / ssh / gh

- `dot_gitconfig.tmpl`: `[user]` name/email templated; `core.autocrlf=input`,
  `excludesfile=~/.gitignore_global`; `color.ui=auto`; `init.defaultBranch=main`;
  `{{ if .work }}` includeIf for `~/code/edf/` → `~/.gitconfig-edf`.
- `dot_gitignore_global`: `.DS_Store`, `node_modules/`, `dist/`, `*.log`,
  `**/.claude/settings.local.json`.
- `private_dot_ssh/config.tmpl`: near-empty, only the `{{ if .work }}` work-hosts
  hook. Keys NEVER managed.
- `dot_config/gh/config.yml`: port verbatim (no secrets — has `co: pr checkout`
  alias, https protocol). NEVER `hosts.yml`.

1Password: `[onepassword] prompt = true` configured but unused in v1 (no secret
reads). Documented in README as a bootstrap prerequisite where secret templates
exist. No dummy secrets.

## Bootstrap

`run_once_before_10-install-packages.sh.tmpl`:
- darwin: install brew if missing, then `brew install starship fzf zoxide ripgrep
  fd direnv tmux neovim zsh-autosuggestions zsh-syntax-highlighting zsh-completions
  1password-cli` (+ chezmoi is already present once bootstrapped).
- linux/apt: `apt-get install` zsh fzf zoxide ripgrep fd-find direnv tmux neovim
  zsh-autosuggestions zsh-syntax-highlighting curl; install starship via script if
  missing.

`run_once_before_10-install-packages.ps1.tmpl` (windows, winget): starship, fzf,
ripgrep, fd, neovim, git, 1Password CLI.

`run_once_after_20-post-setup.sh.tmpl`: warm compinit cache, print chsh hint.

New-machine one-liner (README front-and-center):
```
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply LEBOCQTitouan
```

## Migration plan (this Mac) — executed last, after repo is built & verified

1. Snapshot: `tar czf ~/pre-dotfiles-backup.tgz` of `.zshrc .zshenv .zprofile
   .profile ~/.config/zsh ~/.gitconfig ~/.oh-my-zsh` (best effort).
2. `brew install chezmoi`; `chezmoi init --source <repo>`; `chezmoi diff`; `chezmoi apply`.
3. Verify in a NEW terminal: starship prompt; small `alias` count; `cargot`/`cs`/
   `lclaude` work; tab completion; syntax highlighting + autosuggestions active;
   `zsh -c 'echo $RUSTC_WRAPPER'` → sccache; cold-start timing < 150 ms; idempotent
   second `chezmoi apply`.
4. Only after verification, remove sediment: `~/.oh-my-zsh`, antigen
   (`brew uninstall antigen` if installed) + `/opt/homebrew/share/antigen`,
   `~/.antigen`, old `~/.config/zsh/{antigen.config,zhrc.config,*.zwc,.git,README.md}`,
   `~/.config/fish`, and `~/.profile` once confirmed nothing else sources it.
5. Commit & push to GitHub. Second machine: run the one-liner, verify same checklist.

## Out of scope (v1)

Ghostty migration, eza/bat/atuin, nvim restructure/chezmoiexternal, EDF proxy/cert
automation, age encryption, tau/ECC integration, multi-repo split.
