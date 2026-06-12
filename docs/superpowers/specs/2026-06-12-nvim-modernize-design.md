# nvim modernize — Design

Owner: LBQT. Status: approved 2026-06-12. Worktree-isolated upgrade to the chezmoi
dotfiles repo.

Stay on LazyVim (benchmarked: ~24 ms headless start, maintenance + Rust integration
win — see the LazyVim-vs-alternatives analysis in chat), but fix the rot, add the
languages actually used, guarantee every prerequisite installs on a fresh machine,
and make the custom keymaps self-documenting.

## Why this spec exists

- The committed nvim source has **drifted from what runs**: `lsp.lua` still declares
  the deprecated `tsserver` and `flake8`, while Mason actually runs `vtsls`/`ruff`
  (LazyVim extras silently overrode the hand-written file). Dead code fighting the distro.
- `example.lua` is inert (`if true then return {} end`).
- **No Rust setup** despite Rust being the daily driver.
- The config "works" only because *this* machine accumulated node/rust/lazygit/etc.
  organically. A fresh bootstrap installs neovim but **none** of its prerequisites.

## Conflict surface

Touches `dot_config/nvim/**` and the bootstrap (`run_once_before_10-install-packages.sh.tmpl`
+ a new `run_once_after` warm-up) plus a Nerd Font + JDK + node + lazygit + rustup
addition. Overlaps the Brewfile spec (D) and tmux spec (lazygit) on the package list —
sequence after D if D lands first, else fold the additions into D's Brewfile. The
keymap `desc` work is owned here (the discoverability spec depends on it).

## Pillar 1 — Config hygiene (locked decisions)

1. **Delete `lua/plugins/example.lua`** (dead).
2. **Gut `lua/plugins/lsp.lua`**: remove the `tsserver` + `typescript.nvim` (archived)
   + manual `ensure_installed` blocks. Language servers/formatters/linters are owned
   by LazyVim **extras** (declared in `lazyvim.json`), not hand-rolled here. Keep only
   genuinely-custom bits the user wants (e.g. an emoji completion source — see #4).
3. **Pin colorscheme** explicitly to `tokyonight` (already the installed default) in a
   small `lua/plugins/colorscheme.lua`, so updates never surprise. Remove the stray
   gruvbox reference (it lived only in the dead example.lua).
4. **Completion → migrate to blink.cmp** (LazyVim default; drops the nvim-cmp +
   cmp-emoji custom code). If the emoji source matters, re-add via blink's emoji
   provider; otherwise drop it. *(Vetoable on review — keep nvim-cmp if preferred.)*
5. Resolve the pending LazyVim migration (`install_version 7` → current) by running
   `:LazyExtras`/`:LazyHealth` to a clean state and committing the updated
   `lazyvim.json` + `lazy-lock.json`.

## Pillar 2 — Languages (locked: keep RS, TS/web, PY, LUA, SH, MD, JAVA, DOCKER, TERRAFORM, SQL; drop CMAKE)

Manage languages through LazyVim extras in `lazyvim.json` (the supported mechanism),
not `lsp.lua`. Enable extras:

- `lang.rust` (rustaceanvim + crates.nvim; codelldb already in Mason) — **primary**
- `lang.typescript`, `lang.tailwind`, `linting.eslint`, `formatting.prettier` (web)
- `lang.python` (ruff + pyright; replaces flake8)
- `lang.json`, `lang.markdown`
- `lang.java`, `lang.docker`, `lang.terraform`, `lang.sql`
- Lua + Shell are covered by LazyVim defaults (lua_ls, stylua, shellcheck, shfmt).
- **Drop** CMake (remove cmakelang/cmakelint/neocmakelsp from Mason).

Treesitter: let the extras pull their parsers; ensure the kept-language parsers are
present.

## Pillar 3 — Prerequisites from the get-go (the part that was broken)

LazyVim/Mason need an external toolchain the bootstrap must provide. Extend
`run_once_before_10-install-packages.sh.tmpl`:

- **darwin (brew):** add `node`, `lazygit`, `rustup` (then `rustup default stable` +
  `rustup component add rust-analyzer clippy`), a JDK (`openjdk@17`+ for jdtls), `gh`,
  and a Nerd Font cask (`font-jetbrains-mono-nerd-font`). The C compiler comes free
  with the brew/CLT install.
- **linux (apt):** add `git`, `build-essential`, `nodejs`/`npm`, `default-jdk`,
  `lazygit` (or its release tarball — not in default repos), `gh`; install rustup via
  `rustup-init`; install a Nerd Font to `~/.local/share/fonts`. Handle the Debian
  binary-name traps (`fd-find`→`fdfind`, `bat`→`batcat`) — coordinate with the
  modern-CLI spec's guards.
- **Warm-up** `run_once_after_25-nvim-sync.sh.tmpl` (non-Windows): run headless
  `nvim --headless "+Lazy! sync" +qa` then a Mason/Treesitter install pass, so the
  first interactive launch is already provisioned. Idempotent / best-effort.

## Pillar 4 — Keymaps (locked)

- **Drop** `<C-a>` (restores vim increment-number) and the `dw`→`vb"_d` override
  (restores the core motion).
- **Keep** line-move (`<C-j>/<C-k>`), clipboard yank, neotree focus, LSP rename.
- **Add `desc=` to every custom map** so `which-key.nvim` (already installed) renders
  them in the `<leader>`/prefix menu. Group related maps with which-key groups. This
  is the nvim half of shortcut discoverability — `<leader>` + pause becomes a live,
  always-accurate cheatsheet, and `<leader>sk` searches all keymaps.

## Acceptance criteria

- [ ] On a fresh machine (or CI Linux container) bootstrap → `nvim --headless
      +checkhealth` reports no missing external tools for the kept languages.
- [ ] `rust-analyzer` attaches in a `.rs` file; `crates.nvim` shows Cargo.toml versions.
- [ ] Java/Docker/Terraform/SQL servers attach in their filetypes; CMake no longer
      installed.
- [ ] No `tsserver`, `typescript.nvim`, `flake8`, or `example.lua` remain.
- [ ] `<leader>` menu shows readable descriptions for all custom maps; `<C-a>`
      increments numbers again.
- [ ] First post-bootstrap launch has plugins+parsers+servers already installed (warm-up worked).
- [ ] Nerd Font present → icons render (no tofu).
- [ ] `chezmoi apply` idempotent; `lazy-lock.json` committed.

## Out of scope

nvim as `.chezmoiexternal`/own repo, DAP/debugging UX beyond what `lang.rust` ships,
custom colorscheme authoring, AI/copilot plugins, the zsh/tmux halves of
discoverability (separate spec), Windows nvim.
