return {
  {
    "LazyVim/LazyVim",
    opts = {
      -- Yunagi's colors where Yunagi runs, tokyonight elsewhere (servers)
      colorscheme = vim.uv.fs_stat(vim.fn.expand("~/.local/state/yunagi/colors.json")) and "yunagi" or "tokyonight",
    },
  },
  {
    "folke/snacks.nvim",
    keys = { {
      "<leader>h",
      function()
        Snacks.dashboard()
      end,
      desc = "Start page",
    }, {
      -- Space e: a floating explorer that closes when a file opens; the search box only shows on /
      "<leader>e",
      function()
        Snacks.explorer({ cwd = LazyVim.root(), jump = { close = true }, layout = { preset = "yunagi_float", preview = false, auto_hide = { "input" } } })
      end,
      desc = "Explorer (float)",
    }, {
      -- Space E: the explorer as a sidebar that stays open
      "<leader>E",
      function()
        Snacks.explorer({ cwd = LazyVim.root() })
      end,
      desc = "Explorer (sidebar)",
    } },
    opts = {
      styles = { terminal = { position = "float", width = 0.9, height = 0.9, border = "rounded" } },
      picker = {
        -- In the explorer Alt+h/Left leaves for the tmux pane on the left (not hidden files: that is H)
        -- and Alt+l/Right goes back to the file
        sources = {
          explorer = {
            actions = {
              yunagi_left = function()
                if vim.env.TMUX then vim.fn.system({ "tmux", "select-pane", "-L" }) end
              end,
              yunagi_right = function(picker)
                if picker.main and vim.api.nvim_win_is_valid(picker.main) then vim.api.nvim_set_current_win(picker.main) end
              end,
            },
            win = {
              list = {
                keys = {
                  ["<a-h>"] = "yunagi_left",
                  ["<a-Left>"] = "yunagi_left",
                  ["<a-l>"] = "yunagi_right",
                  ["<a-Right>"] = "yunagi_right",
                },
              },
            },
          },
        },
        layouts = {
          yunagi_float = {
            layout = {
              backdrop = false,
              width = 0.5,
              min_width = 60,
              height = 0.8,
              border = "rounded",
              title = "{title}",
              title_pos = "center",
              box = "vertical",
              { win = "input", height = 1, border = "bottom" },
              { win = "list", border = "none" },
              { win = "preview", height = 0.5, border = "top" },
            },
          },
        },
      },
    },
  },
  -- Alt+h/j/k/l (config/keymaps.lua) moves between windows and on into tmux panes
  {
    "christoomey/vim-tmux-navigator",
    lazy = false,
    init = function()
      vim.g.tmux_navigator_no_mappings = 1
    end,
  },
}
