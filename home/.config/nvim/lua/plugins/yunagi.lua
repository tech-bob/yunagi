return {
  { "nvim-mini/mini.base16", lazy = false, priority = 1000 },
  { "LazyVim/LazyVim", opts = { colorscheme = "yunagi" } },
  {
    "folke/snacks.nvim",
    opts = {
      styles = { terminal = { position = "float", width = 0.9, height = 0.9, border = "rounded" } },
      -- The explorer is a float on the left edge: Ctrl+h goes on to the tmux pane
      picker = { sources = { explorer = { win = { list = { keys = {
        ["<c-h>"] = function()
          if vim.env.TMUX then vim.fn.system({ "tmux", "select-pane", "-L" }) end
        end,
      } } } } } },
    },
  },
  -- Ctrl+h/j/k/l also moves into tmux panes
  {
    "christoomey/vim-tmux-navigator",
    keys = {
      { "<C-h>", "<cmd>TmuxNavigateLeft<cr>" },
      { "<C-j>", "<cmd>TmuxNavigateDown<cr>" },
      { "<C-k>", "<cmd>TmuxNavigateUp<cr>" },
      { "<C-l>", "<cmd>TmuxNavigateRight<cr>" },
    },
  },
}
