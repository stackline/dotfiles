-- Neovim's default color scheme, adjusted for higher contrast.
--
-- Policy:
-- - Keep it subdued but with clear contrast. Readability comes first.
-- - Don't add many colors. When in doubt, leave it white.
-- - Use the same colors for all languages.
--
-- Run :Inspect on a word to find the group that colors it.
vim.o.background = 'dark'
vim.cmd('colorscheme default')

local colors = {
  blue  = '#7ba6e8', -- keywords
  cyan  = '#45c8cf', -- functions and methods
  ochre = '#d9b46a', -- built-ins and types
  green = '#93c98a', -- strings
  lilac = '#b3aae2', -- parameters
  red   = '#e5705f', -- errors and deletions (default: pinkish #ffc0b9)
}

local groups = {
  -- Variables keep the default white.
  Statement = { fg = colors.blue },
  Function  = { fg = colors.cyan },
  Special   = { fg = colors.ochre },
  String    = { fg = colors.green },

  -- Without this, the braces of Lua tables are ochre.
  ['@constructor'] = { link = '@variable' },

  ['@variable.parameter'] = { fg = colors.lilac },
  ['@type']               = { fg = colors.ochre },
  ['@type.definition']    = { link = '@type' },
  ['@variable.member']    = { link = 'Identifier' }, -- pale blue of the default color scheme

  -- Make the background color of hover information in a floating window
  -- the same as editor background color.
  NormalFloat = { link = 'Normal' },

  DiagnosticError = { fg = colors.red },
  Removed         = { fg = colors.red },
  DiffDelete      = { fg = colors.red, bold = true },
  ErrorMsg        = { fg = colors.red },
  StderrMsg       = { fg = colors.red },
}

for name, opts in pairs(groups) do
  vim.api.nvim_set_hl(0, name, opts)
end
