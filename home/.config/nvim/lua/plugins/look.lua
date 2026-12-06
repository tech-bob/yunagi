-- Look: clearer buffer tabs, a top bar instead of the status line, a Yunagi start page,
-- and fixed themes to try with Space uC
local header = [[
██╗   ██╗██╗   ██╗███╗   ██╗ █████╗  ██████╗ ██╗
╚██╗ ██╔╝██║   ██║████╗  ██║██╔══██╗██╔════╝ ██║
 ╚████╔╝ ██║   ██║██╔██╗ ██║███████║██║  ███╗██║
  ╚██╔╝  ██║   ██║██║╚██╗██║██╔══██║██║   ██║██║
   ██║   ╚██████╔╝██║ ╚████║██║  ██║╚██████╔╝██║
   ╚═╝    ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚═╝]]

local accent = { attribute = "fg", highlight = "Keyword" }
local dim = { attribute = "fg", highlight = "Comment" }

return {
  {
    "akinsho/bufferline.nvim",
    opts = {
      options = { indicator = { style = "underline" }, show_buffer_close_icons = false },
      highlights = {
        buffer_selected = { fg = accent, bold = true, italic = false },
        buffer_visible = { fg = dim },
        background = { fg = dim },
        indicator_selected = { sp = accent },
      },
    },
  },
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      local path = { LazyVim.lualine.pretty_path() }
      opts.sections, opts.inactive_sections = {}, {}
      opts.winbar = { lualine_a = { "mode" }, lualine_c = { path }, lualine_z = { "location" } }
      opts.inactive_winbar = { lualine_c = { path } }
      opts.options.disabled_filetypes.winbar = { "snacks_dashboard", "snacks_terminal", "snacks_picker_list", "snacks_picker_input", "lazy", "mason" }
    end,
  },
  -- Folder icons in the same colour as folder names
  { "nvim-mini/mini.icons", opts = { default = { directory = { hl = "Directory" } } } },
  { "folke/snacks.nvim", opts = { dashboard = { preset = { header = header } } } },

  -- Themes to try (Space uC previews them); transparent like Yunagi's
  { "folke/tokyonight.nvim", opts = { transparent = true } },
  { "catppuccin/nvim", name = "catppuccin", opts = { transparent_background = true } },
  { "rose-pine/neovim", name = "rose-pine", lazy = true, opts = { styles = { transparency = true } } },
  { "rebelot/kanagawa.nvim", lazy = true, opts = { transparent = true } },
}
