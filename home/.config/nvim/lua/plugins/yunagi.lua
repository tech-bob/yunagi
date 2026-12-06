return {
  { "nvim-mini/mini.base16", lazy = false, priority = 1000 },
  { "LazyVim/LazyVim", opts = { colorscheme = "yunagi" } },
  {
    "folke/snacks.nvim",
    opts = {
      styles = { terminal = { position = "float", width = 0.9, height = 0.9, border = "rounded" } },
      -- The explorer is a float on the left edge: Alt+h goes on to the tmux pane
      picker = { sources = { explorer = { win = { list = { keys = {
        ["<a-h>"] = function()
          if vim.env.TMUX then vim.fn.system({ "tmux", "select-pane", "-L" }) end
        end,
      } } } } } },
    },
  },
  -- Alt+h/j/k/l (config/keymaps.lua) moves between windows and on into tmux panes
  {
    "christoomey/vim-tmux-navigator",
    lazy = false,
    init = function() vim.g.tmux_navigator_no_mappings = 1 end,
  },
}
