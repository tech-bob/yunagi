-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- The start page comes back when the last file is closed
vim.api.nvim_create_autocmd("BufDelete", {
  group = vim.api.nvim_create_augroup("yunagi_start_page", { clear = true }),
  callback = function()
    vim.schedule(function()
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.bo[b].buflisted and vim.api.nvim_buf_get_name(b) ~= "" then return end
      end
      local cur = vim.api.nvim_get_current_buf()
      local lines = vim.api.nvim_buf_get_lines(cur, 0, -1, false)
      if vim.bo[cur].buftype == "" and vim.api.nvim_buf_get_name(cur) == "" and #lines == 1 and lines[1] == "" then
        Snacks.dashboard()
      end
    end)
  end,
})
