-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Yank
vim.keymap.set("v", "y", '"+y', { noremap = true }) -- yank to clipboard

-- move line
---- Move line down
vim.keymap.set("n", "<C-j>", ":m .+1<CR>==", { noremap = true, silent = true }) -- Alt + j moves current line down
vim.keymap.set("i", "<C-j>", "<Esc>:m .+1<CR>==gi", { noremap = true, silent = true }) -- Alt + j moves line down and stays in insert mode
vim.keymap.set("v", "<C-j>", ":m '>+1<CR>gv=gv", { noremap = true, silent = true }) -- Alt + j moves selected lines down in visual mode
---- Move line up
vim.keymap.set("n", "<C-k>", ":m .-2<CR>==", { noremap = true, silent = true }) -- Alt + k moves current line up
vim.keymap.set("i", "<C-k>", "<Esc>:m .-2<CR>==gi", { noremap = true, silent = true }) -- Alt + k moves line up and stays in insert mode
vim.keymap.set("v", "<C-k>", ":m '<-2<CR>gv=gv", { noremap = true, silent = true }) -- Alt + k moves selected lines up in visual mode

-- Select all
vim.keymap.set("n", "<C-a>", "gg<S-v>G")
-- Delete a word backwards
vim.keymap.set("n", "dw", 'vb"_d')

-- lsp rename in workspace
vim.keymap.set("n", "<leader>r", vim.lsp.buf.rename, { desc = "Rename in workspace (using LSP)" })

-- Neo Tree
vim.keymap.set("n", "<C-e>", "<cmd>Neotree focus<cr>", { desc = "Explorer: Focus Neo-tree", silent = true })
