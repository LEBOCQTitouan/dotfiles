# Git power-ups + commit signing — Design

Owner: LBQT. Status: approved 2026-06-12. Worktree-isolated upgrade to the chezmoi
dotfiles repo.

Make git nicer and trustworthy: [delta](https://github.com/dandavison/delta) for
readable diffs, a small set of high-value aliases, and **SSH commit signing through
the 1Password agent** so commits show "Verified" on GitHub. This is what finally
puts the installed-but-unused 1Password integration to work.

## Conflict surface

Touches `dot_gitconfig.tmpl`, the bootstrap package list (add `git-delta`), and a
new `private_dot_ssh/private_allowed_signers.tmpl`. Parallel-safe with nvim, tmux,
and CI. Mild overlap with the Brewfile spec (D) if D lands first (both edit the
package source) — sequence after D, or merge the one-line delta add.

## Decisions (locked)

1. **delta** as pager for diff/log/blame, with `navigate = true`, line numbers, and
   `side-by-side = false` (keep it terminal-friendly; user can flip locally).
   Installed via Homebrew `git-delta` / apt `git-delta`.
2. **Signing: SSH format via the 1Password agent.** The user has `op` installed.
   This avoids GPG key management and reuses the SSH key already in 1Password.
   - `gpg.format = ssh`
   - `user.signingkey` = the SSH **public** key string (prompted once into chezmoi
     data as `signingkey`, or read from 1Password via `onepasswordRead` — see
     decision 4).
   - `gpg.ssh.program` = OS-templated path to `op-ssh-sign`:
     - darwin: `/Applications/1Password.app/Contents/MacOS/op-ssh-sign`
     - linux: `/opt/1Password/op-ssh-sign` *(verify on the target distro at impl)*
     - windows: `~/AppData/Local/1Password/app/8/op-ssh-sign.exe` *(verify)*
   - `commit.gpgsign = true`, `tag.gpgsign = true`.
   - `gpg.ssh.allowedSignersFile = ~/.ssh/allowed_signers` for local
     `--show-signature` verification.
3. **Signing is gated, not forced everywhere.** Wrap the signing block in
   `{{ if .sign }}` where `sign` is a new `promptBoolOnce` (default true on personal
   machines). A machine without 1Password (e.g. CI, a server) sets `sign=false` and
   git still works. Prevents "cannot sign" failures on bootstrap.
4. **signingkey source.** v1: prompt `signingkey` as a chezmoi string (paste the
   public key once at init). The key is public, so it is safe in the rendered
   `~/.gitconfig` and may even live in the repo data. (A later iteration can switch
   to `onepasswordRead "op://Private/<ssh-item>/public key"` — out of scope here to
   avoid coupling bootstrap to an `op signin`.)
5. **Aliases (in gitconfig `[alias]`):** `s = status -sb`, `lg = log --oneline
   --graph --decorate -20`, `last = log -1 HEAD --stat`, `unstage = reset HEAD --`,
   `amend = commit --amend --no-edit`, `pf = push --force-with-lease`. Keep it small;
   no alias the user has never used.

## File changes

- `dot_gitconfig.tmpl`: add `[core] pager = delta`, `[interactive] diffFilter`,
  `[delta]` block, `[alias]` block, and the `{{ if .sign }}` signing block (with the
  OS-templated `op-ssh-sign` path).
- `.chezmoi.toml.tmpl`: add `sign` (promptBoolOnce, default true) and `signingkey`
  (promptStringOnce, default "") to `[data]`. Guard: only prompt `signingkey` when
  `sign` is true.
- `private_dot_ssh/private_allowed_signers.tmpl`: `{{ .email }} {{ .signingkey }}`
  when `sign` and `signingkey` are set; empty otherwise. **Note:** this file is under
  the v1 `.chezmoiignore` `.ssh/config` exclusion ONLY for `config` — confirm
  `allowed_signers` is NOT ignored (it is a distinct file; the Conductor conflict was
  about `config` only).
- bootstrap: add `git-delta` to brew and apt install lists.

## Acceptance criteria

- [ ] `git config --get gpg.format` → `ssh`; `commit.gpgsign` → `true` on a `sign=true`
      machine.
- [ ] A new commit is signed and shows "Verified" on GitHub (after registering the
      signing key as a *Signing key* in GitHub settings — document this manual step).
- [ ] `git log --show-signature -1` validates against `allowed_signers` locally.
- [ ] `git diff` and `git show` render through delta.
- [ ] On a `sign=false` render, the gitconfig contains no signing block and commits
      work unsigned.
- [ ] All aliases resolve; `chezmoi apply` idempotent; no private key anywhere in repo.

## Out of scope

GPG (non-SSH) signing, reading the signing key from 1Password at render time,
per-repo work-identity signing keys (lives with the future EDF work spec), gitconfig
maintenance/`fsmonitor`, commit-message templates.
