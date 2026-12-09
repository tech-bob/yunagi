-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
vim.keymap.set("i", "jk", "<Esc>")

-- Alt+j/k are for moving between windows (plugins/yunagi.lua), not moving lines
vim.keymap.del({ "i", "v" }, "<M-j>")
vim.keymap.del({ "i", "v" }, "<M-k>")
for key, dir in pairs({
  ["<M-h>"] = "Left", ["<M-j>"] = "Down", ["<M-k>"] = "Up", ["<M-l>"] = "Right",
  ["<M-Left>"] = "Left", ["<M-Down>"] = "Down", ["<M-Up>"] = "Up", ["<M-Right>"] = "Right",
}) do
  vim.keymap.set("n", key, "<cmd>TmuxNavigate" .. dir .. "<cr>")
end
