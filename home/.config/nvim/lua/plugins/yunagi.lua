return {
  { "LazyVim/LazyVim", opts = { colorscheme = "yunagi" } },
  {
    "folke/snacks.nvim",
    keys = { { "<leader>h", function() Snacks.dashboard() end, desc = "Start page" } },
    opts = {
      styles = { terminal = { position = "float", width = 0.9, height = 0.9, border = "rounded" } },
      -- Space e: a floating explorer that closes when a file opens; the search box only shows on /
      picker = { sources = { explorer = {
        jump = { close = true },
        layout = {
          preview = false,
          auto_hide = { "input" },
          layout = {
            backdrop = false, width = 0.5, min_width = 60, height = 0.8,
            border = "rounded", title = "{title}", title_pos = "center",
            box = "horizontal",
            { box = "vertical", { win = "input", height = 1, border = "bottom" }, { win = "list", border = "none" } },
            { win = "preview", width = 0.6, border = "left" },
          },
        },
      } } },
    },
  },
  -- Alt+h/j/k/l (config/keymaps.lua) moves between windows and on into tmux panes
  {
    "christoomey/vim-tmux-navigator",
    lazy = false,
    init = function() vim.g.tmux_navigator_no_mappings = 1 end,
  },
}
