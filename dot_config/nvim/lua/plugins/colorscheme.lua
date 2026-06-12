return {
  -- Pin the colorscheme explicitly so LazyVim updates never swap it out.
  -- (tokyonight is already the installed default; the stray gruvbox ref lived
  -- only in the deleted example.lua.)
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight",
    },
  },
}
