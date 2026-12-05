-- Colours of the current Yunagi theme; follows yunagi-theme while open
local state = (vim.env.XDG_STATE_HOME or vim.fn.expand("~/.local/state")) .. "/yunagi"
local kitty = vim.fn.expand("~/.config/kitty")

local function read(path)
  local f = io.open(path)
  if not f then return "" end
  local s = f:read("a")
  f:close()
  return s
end

local ok, c = pcall(vim.json.decode, read(state .. "/colors.json"))
if not ok or type(c) ~= "table" or not c.primary then
  vim.cmd.colorscheme("tokyonight")
  return
end

local ansi = { "#f7768e", "#9ece6a", "#e0af68", "#7aa2f7", "#bb9af7", "#7dcfff" }
for _, file in ipairs({ kitty .. "/kitty.conf", kitty .. "/matugen.conf" }) do
  for n, hex in read(file):gmatch("\ncolor(%d)%s+(#%x+)") do
    n = tonumber(n)
    if n >= 1 and n <= 6 then ansi[n] = hex end
  end
end

vim.g.colors_name = nil
require("mini.base16").setup({
  palette = {
    base00 = c.surfaceContainer, base01 = c.surfaceContainerHigh, base02 = c.secondaryContainer,
    base03 = c.outlineVariant, base04 = c.outline, base05 = c.text, base06 = c.textDim, base07 = c.text,
    base08 = ansi[1], base09 = ansi[5], base0A = ansi[3], base0B = ansi[2],
    base0C = ansi[6], base0D = c.primary, base0E = ansi[4], base0F = ansi[1],
  },
  use_cterm = false,
})
vim.g.colors_name = "yunagi"

for _, g in ipairs({ "Normal", "NormalNC", "SignColumn", "EndOfBuffer", "LineNr", "FoldColumn" }) do
  vim.api.nvim_set_hl(0, g, { fg = vim.api.nvim_get_hl(0, { name = g }).fg, bg = "none" })
end

if not vim.g.yunagi_watch then
  vim.g.yunagi_watch = true
  local w = vim.uv.new_fs_event()
  w:start(state, {}, vim.schedule_wrap(function(_, name)
    if name == "colors.json" and vim.g.colors_name == "yunagi" then
      vim.defer_fn(function() vim.cmd.colorscheme("yunagi") end, 200)
    end
  end))
end
