-- Look: one top row with mode, open files and position; a Yunagi start page;
-- and tokyonight and catppuccin as fixed themes (Space uC)
local header = [[
██╗   ██╗██╗   ██╗███╗   ██╗ █████╗  ██████╗ ██╗
╚██╗ ██╔╝██║   ██║████╗  ██║██╔══██╗██╔════╝ ██║
 ╚████╔╝ ██║   ██║██╔██╗ ██║███████║██║  ███╗██║
  ╚██╔╝  ██║   ██║██║╚██╗██║██╔══██║██║   ██║██║
   ██║   ╚██████╔╝██║ ╚████║██║  ██║╚██████╔╝██║
   ╚═╝    ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚═╝]]

return {
  -- One row at the top: mode, the open files, position (bufferline off, lualine as the tabline)
  { "akinsho/bufferline.nvim", enabled = false },
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.sections, opts.inactive_sections = {}, {}
      opts.tabline = {
        lualine_a = { "mode" },
        lualine_c = { { "buffers", symbols = { alternate_file = "" }, buffers_color = { active = "YunagiBufActive", inactive = "Comment" } } },
        lualine_z = { "location" },
      }
    end,
  },
  -- Folder icons in the same colour as folder names
  { "nvim-mini/mini.icons", opts = { default = { directory = { hl = "Directory" } } } },
  { "folke/snacks.nvim", opts = { dashboard = { preset = { header = header } } } },

  -- Themes beside yunagi (Space uC); transparent like Yunagi's
  { "folke/tokyonight.nvim", opts = { transparent = true } },
  { "catppuccin/nvim", name = "catppuccin", opts = { transparent_background = true } },
}
