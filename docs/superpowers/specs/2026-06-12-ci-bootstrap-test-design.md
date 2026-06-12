# CI bootstrap test — Design

Owner: LBQT. Status: approved 2026-06-12. Worktree-isolated addition to the
chezmoi dotfiles repo.

A GitHub Actions workflow that proves the new-machine bootstrap still works, on
every push and PR, by running `chezmoi init --apply` end-to-end in a clean Linux
container and asserting the result. Closes the original spec §7 gap ("test in a
Linux container/VM at minimum") — nothing currently verifies the bootstrap.

## Conflict surface

Touches **only** `.github/**`. Zero overlap with every other spec — fully
parallel-safe.

## Problem the CI must handle

- **Non-interactive init.** `.chezmoi.toml.tmpl` uses `promptBoolOnce`/
  `promptStringOnce`. The `--promptBool`/`--promptString` flags do NOT feed the
  `*Once` variants (verified during v1 migration). The Once functions read existing
  config data. → CI pre-seeds `~/.config/chezmoi/chezmoi.toml` with
  `[data] work / email / name` before `chezmoi init`, so no prompt fires.
- **Package install.** `run_once_before_10-install-packages.sh.tmpl` runs the apt
  branch on Linux (`apt-get install …`). The runner must allow `sudo apt-get`
  (GitHub `ubuntu-latest` does). This exercises the real bootstrap path.
- **No 1Password.** v1 has zero secret reads, so `op` is not required; `[onepassword]
  prompt = true` is inert. CI does not install or sign in to `op`.

## Design

`.github/workflows/ci.yml`:

- Triggers: `push`, `pull_request`, `workflow_dispatch`.
- Job matrix (start with one, leave room to grow): `ubuntu-latest`. (macOS runner is
  a fast-follow once the Linux path is green — Homebrew on macOS runners is slow and
  flaky; gate it behind `workflow_dispatch` initially.)
- Steps:
  1. `actions/checkout`.
  2. Pre-seed `~/.config/chezmoi/chezmoi.toml` (`work=false`, a test email, name).
  3. Install chezmoi (`sh -c "$(curl -fsLS get.chezmoi.io)"`).
  4. `chezmoi init --apply --source="$GITHUB_WORKSPACE" --verbose`.
  5. **Assertions:** `~/.zshrc`, `~/.gitconfig`, `~/.config/zsh/40-aliases.zsh`,
     `~/.config/starship.toml`, `~/.config/tmux/tmux.conf` exist and have expected
     content; `~/.gitconfig` contains the seeded email; no `hosts.yml` written.
  6. **Idempotency:** second `chezmoi apply`; assert `chezmoi status` is empty.
  7. **Lint (separate job, fast):** `chezmoi execute-template` over every `.tmpl`
     against test data to catch template syntax errors without a full apply;
     `shellcheck` the `run_once_*.sh.tmpl` bodies (render first, then shellcheck).

## Decisions (locked)

1. Single `ubuntu-latest` job to start; macOS behind `workflow_dispatch`. Avoid
   burning CI minutes on slow Homebrew until the Linux contract is stable.
2. Pre-seed config (not prompt flags) for non-interactive data — the only mechanism
   that works with `promptXOnce`.
3. Assertions are explicit file+content checks, not just "exit 0" — a silent partial
   apply must fail the build.
4. Template-lint + shellcheck run as a fast parallel job so syntax breaks fail in
   ~30 s without waiting on the full apply.

## Acceptance criteria

- [ ] Workflow runs on push/PR and passes on the current `main`.
- [ ] A deliberately broken template (local experiment) fails the lint job.
- [ ] A deliberately missing managed file fails the assertion step.
- [ ] Idempotency step fails if a second apply reports changes.
- [ ] No interactive prompt ever blocks the run.
- [ ] Total green-path runtime < ~5 min.

## Out of scope

macOS runner as a required check, Windows runner, matrix across Ubuntu versions,
caching Homebrew, testing `work=true` rendering (add when work support is real),
secret/op integration tests.
