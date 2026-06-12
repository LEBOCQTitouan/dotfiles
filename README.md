# dotfiles

Single [chezmoi](https://www.chezmoi.io)-managed dotfiles repo. Portable across
macOS (Apple Silicon, primary), Linux, WSL2, and native Windows. No frameworks,
minimal dependencies, machine divergence via templates, secrets via 1Password.

## Bootstrap a new machine

```sh
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply LEBOCQTitouan
```

This installs chezmoi, clones this repo, prompts for machine data (`work`,
`email`, `profile`), installs packages via `run_once_before_*`, applies the config,
and warms the completion cache via `run_once_after_*`.

On macOS the package step uses Homebrew; on Debian/Ubuntu it uses `apt`; on Windows
it uses `winget` (PowerShell layer).

## Profiles (headless boxes)

`chezmoi init` prompts `Profile (desktop|server-dev|server-ops)`; unknown values
fall back to the heavy (`desktop`) path. The profile scales how much config lands:

| Profile | Use | nvim | tmux | git |
| --- | --- | --- | --- | --- |
| `desktop` | the Mac (default) | full LazyVim | TPM + resurrect | delta + signing |
| `server-dev` | persistent dev box | full LazyVim | TPM + resurrect | delta, no signing |
| `server-ops` | persistent ops box | minimal nvim (no plugins) | keybinds, **no TPM** | plain, no delta |

Two helper bools are derived from `profile` in `.chezmoi.toml.tmpl` and gate the
heavy blocks: `delta` (false only on `server-ops`) and `heavy` (false only on
`server-ops`). A managed `~/.bashrc` (`dot_bashrc.tmpl`) ships on every profile as a
fallback for zsh-less boxes.

### Ephemeral containers (no chezmoi)

For a throwaway `docker run` / `kubectl exec` / CI debug shell — bash, often root —
skip the full clone and drop a sane `~/.bashrc`:

```sh
curl -fsSL https://raw.githubusercontent.com/titouanlebocq/dotfiles/main/scripts/headless-bootstrap.sh | sh
```

No installs, no git clone, idempotent (re-running appends nothing). For persistent
boxes use chezmoi with `profile = server-dev` or `server-ops` instead.

## macOS packages (Brewfile)

The macOS toolset lives in the root [`Brewfile`](Brewfile) — the single source of
truth, applied by `brew bundle` from the darwin branch of
`run_once_before_10-install-packages.sh.tmpl`. Add or remove a macOS package by
editing the `Brewfile`, not the bootstrap script. (`Brewfile` is in
`.chezmoiignore` — it is build input, like `docs/`, never written to `~`.) The
Linux/apt list stays inline in that script; `brew bundle` is Homebrew-only.

The bootstrap never runs `brew bundle cleanup` — it would uninstall anything not
listed and cascade autoremoves. To prune to exactly the `Brewfile` manually:

```sh
brew bundle cleanup --file="$(chezmoi source-path)/Brewfile"
```

## Repo map

| Source | Target | Notes |
| --- | --- | --- |
| `dot_zshenv` | `~/.zshenv` | sccache env (non-interactive too) |
| `dot_zprofile.tmpl` | `~/.zprofile` | brew shellenv, macOS only |
| `dot_zshrc` | `~/.zshrc` | sources `~/.config/zsh/*.zsh` |
| `dot_config/zsh/` | `~/.config/zsh/` | numbered modules `00`–`70` |
| `dot_config/starship.toml` | `~/.config/starship.toml` | prompt |
| `dot_config/tmux/` | `~/.config/tmux/` | 4 conf files, macOS guarded in-file |
| `dot_config/nvim/` | `~/.config/nvim/` | LazyVim tree |
| `dot_config/gh/config.yml` | `~/.config/gh/config.yml` | **never** `hosts.yml` (tokens) |
| `dot_gitconfig.tmpl` | `~/.gitconfig` | name/email templated; work includeIf |
| `dot_gitignore_global` | `~/.gitignore_global` | global excludes |
| `private_dot_ssh/config.tmpl` | `~/.ssh/config` | **not applied in v1** (ignored); kept for v2 work-host hook; keys never managed |
| `windows/` | Windows paths | PowerShell profile; ignored off Windows |

## Local, unmanaged overrides

`~/.config/zsh/90-local.zsh` is **not managed** by chezmoi (listed in
`.chezmoiignore`). The `*.zsh` glob in `~/.zshrc` sources it automatically if present.
Put machine-specific, secret, or experimental shell config there — it will never be
committed to this repo.

## Secrets (1Password)

`[onepassword] prompt = true` is configured but **unused in v1** (no secret reads).
When a template needs a secret, use `{{ onepasswordRead "op://vault/item/field" }}`
and ensure `op` CLI is installed and `op signin` has run before `chezmoi apply`.

## Work machines

`chezmoi init` prompts `Is this a work machine (EDF)`. When `work=true`,
`dot_gitconfig.tmpl` renders an `includeIf` for `~/code/edf/` and
`private_dot_ssh/config.tmpl` renders work hosts. EDF proxy/cert automation is v2 —
the `work` flag is only a hook in v1.

## Day-to-day

```sh
chezmoi edit ~/.zshrc      # edit source, not target
chezmoi diff               # preview pending changes
chezmoi apply              # apply (idempotent)
chezmoi update             # git pull + apply
```
