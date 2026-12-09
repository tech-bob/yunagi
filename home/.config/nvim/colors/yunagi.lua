-- Catppuccin in the colours of the current Yunagi theme; follows yunagi-theme while open
local state = (vim.env.XDG_STATE_HOME or vim.fn.expand("~/.local/state")) .. "/yunagi"
local kitty = vim.fn.expand("~/.config/kitty")

local function read(path)
  local f = io.open(path)
  if not f then return "" end
  local s = f:read("a")
  f:close()
  return s
end

-- Theme colours (Quickshell names) and the terminal palette; the yunagi theme has no palette of its own
local ok, c = pcall(vim.json.decode, read(state .. "/colors.json"))
if not ok or type(c) ~= "table" then c = {} end
local ansi = {}
for _, file in ipairs({ kitty .. "/kitty.conf", kitty .. "/matugen.conf" }) do
  for n, hex in read(file):gmatch("\ncolor(%d+)%s+(#%x+)") do ansi[tonumber(n)] = hex end
end

local colors = {
  base = c.surfaceContainer, mantle = c.surface, crust = c.surface,
  surface0 = c.surfaceContainerHigh, surface1 = c.surfaceContainerHighest, surface2 = c.secondaryContainer,
  overlay0 = c.outlineVariant, overlay1 = c.outline, overlay2 = c.outline,
  subtext0 = c.textDim, subtext1 = c.textDim, text = c.text,
  mauve = c.primary, lavender = ansi[12], blue = ansi[4], sapphire = ansi[12], sky = ansi[14], teal = ansi[6],
  green = ansi[2], yellow = ansi[3], peach = ansi[11], maroon = ansi[9], red = ansi[1],
  pink = ansi[5], flamingo = ansi[13], rosewater = ansi[15],
}

require("lazy").load({ plugins = { "catppuccin" } })
local opts = vim.deepcopy(LazyVim.opts("catppuccin"))
opts.flavour = "mocha"
opts.transparent_background = true
opts.color_overrides = { mocha = colors }
-- Folders, the start page logo and icons, and the current line number in the theme's accent; clearer line numbers
opts.custom_highlights = function(p)
  return {
    Directory = { fg = p.mauve },
    SnacksDashboardHeader = { fg = p.mauve },
    SnacksDashboardIcon = { fg = p.mauve },
    SnacksDashboardDesc = { fg = p.text },
    SnacksDashboardKey = { fg = p.overlay1 },
    SnacksDashboardFooter = { fg = p.overlay1 },
    SnacksDashboardSpecial = { fg = p.mauve },
    YunagiBufActive = { fg = p.mauve, bold = true },
    LineNr = { fg = p.overlay1 },
    CursorLineNr = { fg = p.mauve, bold = true },
    Visual = { bg = p.surface2, bold = true },
  }
end
require("catppuccin").setup(opts)
require("catppuccin").load("mocha")
vim.g.colors_name = "yunagi"

if not vim.g.yunagi_watch then
  vim.g.yunagi_watch = true
  local w = vim.uv.new_fs_event()
  w:start(state, {}, vim.schedule_wrap(function(_, name)
    if name == "colors.json" and vim.g.colors_name == "yunagi" then
      vim.defer_fn(function() vim.cmd.colorscheme("yunagi") end, 200)
    end
  end))
end
