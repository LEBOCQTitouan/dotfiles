return {
  -- package manager for Neovim : install and manage LSP servers, DAP servers, linters, and formatters
  {
    "williamboman/mason.nvim",
    "williamboman/mason-lspconfig.nvim",
    opts = function(_, opts)
      vim.list_extend(opts.ensure_installed, {
        "luacheck",
        "shellcheck",
        "shfmt",
        "tailwindcss-language-server",
        "typescript-language-server",
        "css-lsp",
      })
    end,
  },
  -- lsp servers
  {
    "neovim/nvim-lspconfig",
  },
  -- completion dropdown
  {
    "nvim-cmp",
    -- Add "cmp-emoji" as a dependency to enable emoji suggestions
    dependencies = { "hrsh7th/cmp-emoji" },
    opts = function(_, opts)
      -- allowing emojis to appear in the autocompletion suggestions
      table.insert(opts.sources, { name = "emoji" })
    end,
  },
}
