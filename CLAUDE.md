# dotfiles — agent operating rules

chezmoi **source** repo. Edit source files here (`dot_*`, `*.tmpl`, `run_once_*`),
never the live `~`. README.md has the repo map + bootstrap.

## Deliverables are committed in full

Plans and specs under `docs/superpowers/**` are part of the deliverable, not
scratch — commit them with the implementation. Never leave planned work
untracked. (`docs/**` is in `.chezmoiignore`, so it ships as repo docs only,
never applied to a target.)

## Verify in a sandbox HOME — never `chezmoi apply` to the real home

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
HOME="$SBX" chezmoi managed --source="$PWD"                  # what's managed
HOME="$SBX" chezmoi cat     --source="$PWD" "$SBX/<target>"  # render a file
HOME="$SBX" chezmoi apply   --source="$PWD" "$SBX/<subtree>" # apply (scoped)
HOME="$SBX" chezmoi status  --source="$PWD" "$SBX/<subtree>" # empty = idempotent
```

- Seed the config so chezmoi runs non-interactively (no prompts).
- Idempotent = second `apply` is a no-op AND `status` is empty.
- "config file template has changed" is a benign warning from the hand-seeded
  `chezmoi.toml`, not a pending change.
- Keep apply offline by pre-creating any dir a `run_once` would `git clone` into.

## Template / script conventions

- Shell scripts: `#!/bin/sh`, `set -eu`, OS gates `{{ if eq .chezmoi.os "darwin" }}` / `{{ if ne .chezmoi.os "windows" }}`.
- Prefer non-templated in-file OS guards (`if-shell "uname -s | grep -q Darwin"`) over renaming a file to `.tmpl`, when the file isn't otherwise a template.
- `run_once_before_NN-*` ordering: packages `10`, tpm `15`; `run_once_after_*` = post-setup.

## tmux config verification gotcha

- `tmux -f <conf> start-server` shows DEFAULT key tables; create a session
  (`new-session -d`) before `list-keys` to see your overrides.
- `source ~/.config/tmux/*.conf` resolves against `$HOME` — a sandbox HOME must
  contain the real conf files (copy them in) or sub-configs silently don't load.

## Conductor worktrees

Sibling dirs under `conductor/workspaces/dotfiles/` are worktrees, one branch per
focused change. Stay in scope; if a request belongs to another workspace's branch,
say so rather than crossing over.
