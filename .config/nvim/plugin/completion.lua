------------------------------------------------------------
-- Insert mode
------------------------------------------------------------
vim.o.autocomplete = true
vim.o.complete = '.' -- Complete words in the current buffer.
vim.o.completeopt = 'menuone,noselect,popup,fuzzy'
vim.o.pumborder = 'rounded'

-- By default, words in the buffer come before LSP candidates. Put LSP candidates first, so that
-- <Tab> prefers the one with documentation and auto-import when both have the same word.
local function lsp_first(a, b)
  local item_a = vim.tbl_get(a, 'user_data', 'nvim', 'lsp', 'completion_item')
  local item_b = vim.tbl_get(b, 'user_data', 'nvim', 'lsp', 'completion_item')
  if item_a and item_b then
    return (item_a.sortText or item_a.label) < (item_b.sortText or item_b.label)
  elseif item_a or item_b then
    return item_a ~= nil
  end
  return a.word < b.word
end

-- Add LSP candidates only where a language server is attached.
-- NOTE: Don't add `o` to the global value. Some ftplugins (e.g. sql, ruby) set a legacy
-- omnifunc, and it would run on every keystroke.
vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('UserLspCompletion', {}),
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if not client or not client:supports_method('textDocument/completion', ev.buf) then
      return
    end
    vim.bo[ev.buf].complete = 'o,.'
    vim.lsp.completion.enable(true, client.id, ev.buf, {
      autotrigger = true,
      cmp = lsp_first,
      convert = function()
        return { menu = '[LSP]' }
      end,
    })
  end,
})

local function pum_visible()
  return vim.fn.pumvisible() == 1
end

-- Window of the documentation popup, or nil if it isn't shown.
local function docs_winid()
  local winid = pum_visible() and vim.fn.complete_info({ 'selected' }).preview_winid
  return winid and vim.api.nvim_win_is_valid(winid) and winid or nil
end

-- Neither 'pumborder' nor 'winborder' applies to the documentation popup, so add the border here.
local function add_docs_border()
  local winid = docs_winid()
  if not winid then
    return
  end
  local config = vim.api.nvim_win_get_config(winid)
  local menu_left = vim.fn.pum_getpos().col - 1 -- `col` is the inside of the menu border.

  -- The border takes 2 more columns. Make room for it so that it doesn't go under the menu.
  local width, col = config.width, config.col
  if col > menu_left then
    width = math.min(width, vim.o.columns - col - 2)
  else
    width = math.min(width, menu_left - 2)
    col = menu_left - width - 2
  end
  if width < 1 then
    return
  end
  vim.api.nvim_win_set_config(winid, {
    relative = 'editor',
    row = config.row,
    col = col,
    width = width,
    border = 'rounded',
  })

  -- Keep the bottom border above the statusline and the command line.
  local max_height = vim.o.lines - vim.o.cmdheight - 1 - config.row - 2
  local text_height = vim.api.nvim_win_text_height(winid, {}).all
  vim.api.nvim_win_set_height(winid, math.max(1, math.min(text_height, max_height)))
end

local docs_group = vim.api.nvim_create_augroup('UserCompletionDocs', {})
vim.api.nvim_create_autocmd('CompleteChanged', {
  group = docs_group,
  callback = vim.schedule_wrap(add_docs_border),
})
-- Most language servers return the documentation later, in response to this request.
vim.api.nvim_create_autocmd('LspRequest', {
  group = docs_group,
  callback = function(ev)
    local request = ev.data.request
    if request.method == 'completionItem/resolve' and request.type == 'complete' then
      vim.schedule(add_docs_border)
    end
  end,
})

local function imap(lhs, rhs, desc)
  vim.keymap.set('i', lhs, rhs, { expr = true, silent = true, desc = desc })
end

-- "TAB" key: Accept the selected item, or the first one if nothing is selected.
-- Otherwise jump in the snippet, which is what the default mapping does.
local function accept_or(direction, key)
  return function()
    if pum_visible() then
      local selected = vim.fn.complete_info({ 'selected' }).selected
      return selected == -1 and '<Down><C-y>' or '<C-y>'
    end
    if vim.snippet.active({ direction = direction }) then
      return ('<Cmd>lua vim.snippet.jump(%d)<CR>'):format(direction)
    end
    return key
  end
end
imap('<Tab>', accept_or(1, '<Tab>'), 'Completion: accept')
imap('<S-Tab>', accept_or(-1, '<S-Tab>'), 'Completion: accept')

-- <C-p>, <C-n>: Do not insert text when selecting completion candidates,
-- just like when pressing <Up> and <Down> keys.
imap('<C-p>', function() return pum_visible() and '<Up>' or '<C-p>' end, 'Completion: previous item')
imap('<C-n>', function() return pum_visible() and '<Down>' or '<C-n>' end, 'Completion: next item')

vim.keymap.set('i', '<C-Space>', vim.lsp.completion.get, { desc = 'Completion: trigger LSP' })

-- "ENTER" key: Insert a line break without accepting the selected item.
-- NOTE: This replaces the mapping of nvim-autopairs (map_cr), so call its function here.
vim.keymap.set('i', '<CR>', function()
  local close_menu = pum_visible() and vim.keycode('<C-e>') or ''
  return close_menu .. require('nvim-autopairs').autopairs_cr()
end, { expr = true, silent = true, replace_keycodes = false, desc = 'Line break' })

-- Scroll the documentation popup.
local function scroll_docs(key, scroll)
  vim.keymap.set('i', key, function()
    if not pum_visible() then
      vim.api.nvim_feedkeys(vim.keycode(key), 'n', false)
      return
    end
    local winid = docs_winid()
    if winid then
      vim.api.nvim_win_call(winid, function()
        vim.cmd.normal({ '4' .. vim.keycode(scroll), bang = true })
      end)
    end
  end, { desc = 'Completion: scroll documentation' })
end
scroll_docs('<C-b>', '<C-y>')
scroll_docs('<C-f>', '<C-e>')


------------------------------------------------------------
-- Command-line mode
-- ref. :help cmdline-autocompletion
------------------------------------------------------------
vim.api.nvim_create_autocmd('CmdlineChanged', {
  group = vim.api.nvim_create_augroup('UserCmdlineCompletion', {}),
  pattern = '[:/\\?]',
  callback = function()
    -- Don't show the menu for commands including "w" or "q".
    if vim.fn.getcmdtype() == ':' and vim.fn.getcmdline():find('[wq]') then
      vim.o.wildmode = 'full'
      return
    end
    -- Show the menu without selecting an item. <Tab> selects the first one.
    vim.o.wildmode = 'noselect:lastused,full'
    vim.fn.wildtrigger()
  end,
})

-- Keep <Up> and <Down> for the command-line history even while the menu is shown.
for _, key in ipairs({ '<Up>', '<Down>' }) do
  vim.keymap.set('c', key, function()
    return vim.fn.wildmenumode() == 1 and '<C-e>' .. key or key
  end, { expr = true })
end
