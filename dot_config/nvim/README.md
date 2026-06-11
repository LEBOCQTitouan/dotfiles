# 💤 LazyVim config Titouan LEBOCQ

A config based on [LazyVim](https://github.com/LazyVim/LazyVim).

## LSP management

Refer to [lsp.lua](https://github.com/LEBOCQTitouan/lazy-vim-config/blob/main/lua/plugins/lsp.lua) file for entire configuration. This configuration is based on the following libraries (presented based on mandatory load order):

1. [williamboman/mason-lspconfig.nvim](https://github.com/williamboman/mason-lspconfig.nvim) & [williamboman/mason-lspconfig.nvim](https://github.com/williamboman/mason-lspconfig.nvim) : These libraries enhance the Neovim LSP experience by automating the installation and management of language servers. mason.nvim handles downloading and managing various tools, while mason-lspconfig.nvim integrates directly with nvim-lspconfig for seamless LSP installation and setup.
2. [neovim/nvim-lspconfig](https://github.com/neovim/nvim-lspconfig) : This core library for Neovim’s LSP configuration provides support for a wide range of language servers. It simplifies setting up LSP features like auto-completion, diagnostics, and formatting, allowing you to configure individual servers for TypeScript and other languages.
3. [nvim-cmp](https://github.com/hrsh7th/nvim-cmp) & [nvim-cmp-emoji](https://github.com/hrsh7th/cmp-emoji) : nvim-cmp provides a flexible and highly customizable completion engine for Neovim, supporting multiple sources like LSP, buffer, and path completions. cmp-emoji adds emoji suggestions, enhancing the editor’s user experience, especially in documentation or comments.
