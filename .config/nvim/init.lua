------------------------------------------------------------
-- vim.g
------------------------------------------------------------
-- Disable unused default plugins
-- vim.g.did_indent_on             = 1 -- Loading indent files for file types.
vim.g.did_install_default_menus = 1
vim.g.did_install_syntax_menu   = 1
-- vim.g.did_load_filetypes        = 1 -- Detecting file types.
-- vim.g.did_load_ftplugin         = 1 -- Loading plugins for file types.
vim.g.loaded_2html_plugin       = 1
vim.g.loaded_getscript          = 1
vim.g.loaded_getscriptPlugin    = 1
vim.g.loaded_gzip               = 1
vim.g.loaded_man                = 1
vim.g.loaded_matchit            = 1
-- vim.g.loaded_matchparen         = 1 -- Highlighting matching parens.
vim.g.loaded_netrw              = 1
vim.g.loaded_netrwFileHandlers  = 1
vim.g.loaded_netrwPlugin        = 1
vim.g.loaded_netrwSettings      = 1
vim.g.loaded_remote_plugins     = 1
vim.g.loaded_rrhelper           = 1
vim.g.loaded_shada_plugin       = 1
vim.g.loaded_spellfile_plugin   = 1
vim.g.loaded_tar                = 1
vim.g.loaded_tarPlugin          = 1
vim.g.loaded_tutor_mode_plugin  = 1
vim.g.loaded_vimball            = 1
vim.g.loaded_vimballPlugin      = 1
vim.g.loaded_zip                = 1
vim.g.loaded_zipPlugin          = 1
vim.g.skip_loading_mswin        = 1

-- Disable unused providers
vim.g.loaded_python3_provider   = 0
vim.g.loaded_ruby_provider      = 0
vim.g.loaded_node_provider      = 0
vim.g.loaded_perl_provider      = 0

vim.g.mapleader = " "


------------------------------------------------------------
-- vim.opt
------------------------------------------------------------
vim.opt.ambiwidth = "single"    -- Display East Asian Ambiguous Width characters in 1 byte
vim.opt.backup = false          -- Don't make a backup file (~[file name])
vim.opt.expandtab = true
vim.opt.fixeol = false
vim.opt.foldlevelstart = 99     -- Don't always fold
vim.opt.formatoptions = "tcrqj" -- Add `r` option (automatically insert comment leader after hitting <Enter>)
vim.opt.ignorecase = true
vim.opt.incsearch = true
vim.opt.laststatus = 3          -- Have a global statusline at the bottom instead of one for each window
vim.opt.list = true             -- (default off) Show tabs, trailing spaces, non-breakable space characters
vim.opt.modeline = false        -- (default true)
vim.opt.mouse = ""              -- Disable mouse support
vim.opt.number = true
vim.opt.scrolloff = 5           -- (default 0)
vim.opt.shiftwidth = 2
vim.opt.shortmess:append("I")   -- Don't display intro message when starting vim
vim.opt.showtabline = 2         -- Always show tab line
vim.opt.signcolumn = "yes"
vim.opt.splitbelow = true       -- Open splited window to below
vim.opt.splitright = true       -- Open splited window to right
vim.opt.swapfile = false        -- Don't make a swap file (.swp)
vim.opt.tabstop = 2
vim.opt.tagcase = "match"       -- Search a tag file case-sensitively
vim.opt.updatetime = 300        -- Fire CursorHold event immediately and display diagnostic message
vim.opt.winborder = 'rounded'   -- (default "") Default border style for floating windows
vim.opt.wrap = false


------------------------------------------------------------
-- vim.keymap
------------------------------------------------------------
-- Since space is used as leader key, nothing is done with space alone.
vim.keymap.set('n', '<Space>', '<Nop>', {})

-- Tab jump: jump to the target tab by specify the number (t1, t2, t3...)
for n = 1, 9 do
  vim.keymap.set('n', 't'..n, ':<C-u>tabnext' .. n .. '<CR>', { silent = true })
end

vim.keymap.set('n', 'tc', ':tablast <bar> tabnew<CR>', { silent = true })
vim.keymap.set('n', 'tx', ':tabclose<CR>', { silent = true })
vim.keymap.set('n', 'tn', ':tabnext<CR>', { silent = true })
vim.keymap.set('n', 'tp', ':tabprevious<CR>', { silent = true })


------------------------------------------------------------
-- vim.diagnostic
------------------------------------------------------------
vim.diagnostic.config({
  -- Override default (false): sort multiple diagnostics by severity (error > warn > info > hint)
  severity_sort = true,
  virtual_text = true,
})

vim.keymap.set('n', 'tt', function()
  if vim.fn.getqflist({ winid = 0 }).winid ~= 0 then
    vim.cmd.cclose()
  else
    vim.diagnostic.setqflist()
  end
end, { desc = 'Diagnostics (quickfix)' })


------------------------------------------------------------
-- vim.pack
------------------------------------------------------------
-- Cache byte-compiled Lua modules to speed up startup.
vim.loader.enable()

-- Update treesitter parsers together with nvim-treesitter.
-- NOTE: Define this before vim.pack.add(), which may trigger the event.
vim.api.nvim_create_autocmd('PackChanged', {
  callback = function(ev)
    if ev.data.spec.name ~= 'nvim-treesitter' or ev.data.kind ~= 'update' then
      return
    end
    local task = require('nvim-treesitter').update(nil, { summary = true })
    -- In headless mode, nvim quits right after the update, so wait for the parsers to be compiled.
    if #vim.api.nvim_list_uis() == 0 then
      task:wait(300000)
    end
  end,
})

local function gh(repo)
  return 'https://github.com/' .. repo
end

-- `data.load` is a flag of our own, read by the `load` function at the end of this call.
-- `false` means: install the plugin, but don't load it at startup.
vim.pack.add({
  -- Vim script plugins
  gh('junegunn/fzf'),
  gh('junegunn/fzf.vim'),     -- fuzzy finder
  gh('tpope/vim-fugitive'),   -- git wrapper

  -- Lua plugins
  {
    src = gh('EdenEast/nightfox.nvim'), -- color scheme
    -- ref. https://github.com/termstandard/colors#truecolor-detection
    data = { load = vim.env.COLORTERM == 'truecolor' },
  },
  gh('nvim-tree/nvim-web-devicons'),    -- used by alpha-nvim, lspsaga.nvim and lualine.nvim
  gh('williamboman/mason.nvim'),
  gh('neovim/nvim-lspconfig'),          -- configs for Neovim LSP
  gh('folke/lazydev.nvim'),             -- enable lua-language-server to support Neovim lua API
  gh('nvimdev/lspsaga.nvim'),
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' },
  { src = gh('RRethy/nvim-treesitter-endwise'), data = { load = false } },
  gh('hrsh7th/nvim-cmp'),               -- completion engine
  gh('hrsh7th/cmp-nvim-lsp'),           -- completion source for neovim builtin LSP client
  gh('hrsh7th/cmp-buffer'),             -- completion source for buffer words
  gh('hrsh7th/cmp-path'),               -- completion source for path
  gh('hrsh7th/cmp-cmdline'),            -- completion source for vim's cmdline
  gh('onsails/lspkind.nvim'),           -- pictograms for completion items
  gh('goolord/alpha-nvim'),             -- start screen
  gh('windwp/nvim-autopairs'),
  gh('nvim-lualine/lualine.nvim'),      -- statusline and tabline
  gh('lewis6991/gitsigns.nvim'),        -- display git diff signs
}, {
  load = function(plugin)
    if vim.tbl_get(plugin.spec, 'data', 'load') ~= false then
      -- With the bang, `plugin/` files are sourced later in the normal startup sequence.
      vim.cmd.packadd({ plugin.spec.name, bang = true })
    end
  end,
})

-- Run the callback only for the first matching event.
-- `once = true` is not enough because it applies to each pattern separately.
local function on_first(event, pattern, callback)
  local id
  id = vim.api.nvim_create_autocmd(event, {
    pattern = pattern,
    callback = function(ev)
      vim.api.nvim_del_autocmd(id)
      callback(ev)
    end,
  })
end

on_first('FileType', 'lua', function()
  require('lazydev').setup({})
end)

-- Load it only for the filetypes that use `end`-like keywords.
on_first('FileType', { 'bash', 'lua', 'ruby', 'sh' }, function(ev)
  vim.cmd.packadd('nvim-treesitter-endwise')
  -- The FileType autocommand of the plugin misses the current event, so attach it here.
  local lang = vim.treesitter.language.get_lang(ev.match)
  if require('nvim-treesitter-endwise').is_supported(lang) then
    require('nvim-treesitter.endwise').attach(ev.buf)
  end
end)

on_first('InsertEnter', '*', function()
  require('nvim-autopairs').setup({})
end)

on_first('LspAttach', '*', function(ev)
  require('lspsaga').setup({
    lightbulb = { enable = false },
    symbol_in_winbar = { enable = true },
  })
  -- The LspAttach autocommand of the plugin misses the current event, so run it here.
  vim.api.nvim_exec_autocmds('LspAttach', {
    group = 'LspsagaSymbols',
    buffer = ev.buf,
    data = ev.data,
    modeline = false,
  })
end)


------------------------------------------------------------
-- ctags
------------------------------------------------------------
-- TODO: migrate later
--
-- -- Show the list when it has many candidates
-- -- Use :tjump instead of :tag
-- nnoremap <C-]> g<C-]>


------------------------------------------------------------
-- Set character widths
------------------------------------------------------------
vim.api.nvim_set_var('cellwidths', {
  { 0x2192, 0x2192, 2 }, -- Rightwards arrow
  { 0x2605, 0x2605, 2 }  -- Black star
})


------------------------------------------------------------
-- Autocommands
------------------------------------------------------------
-- Sync yank (not delete) to macOS clipboard via pbcopy/pbpaste
-- Note: As d doesn't call external process, it's lighter than clipboard=unnamedplus.
vim.api.nvim_create_autocmd('TextYankPost', {
  callback = function()
    if vim.v.event.operator == 'y' then
      vim.fn.setreg('+', vim.v.event.regcontents, vim.v.event.regtype)
    end
  end,
})

local augroup = vim.api.nvim_create_augroup('init_vim_autocommands', { clear = true })

-- Pre-allocate the winbar row so lspsaga breadcrumbs don't shift the layout when they appear.
-- Skip sql (dwh-dbt): there are no breadcrumbs there, so the row would be wasted.
-- Set it per window: an empty local value falls back to a non-empty global one,
-- so a global " " could not be turned off for sql.
vim.api.nvim_create_autocmd('FileType', {
  group = augroup,
  pattern = '*',
  callback = function()
    if vim.bo.filetype ~= 'sql' then
      vim.wo.winbar = ' '
    end
  end,
})

-- When editing a file, always jump to the last cursor position
vim.api.nvim_create_autocmd('BufReadPost', {
  group = augroup,
  callback = function()
    local mark = vim.api.nvim_buf_get_mark(0, '"')
    local lcount = vim.api.nvim_buf_line_count(0)
    if mark[1] > 0 and mark[1] <= lcount then
      vim.api.nvim_win_set_cursor(0, mark)
    end
  end,
})
