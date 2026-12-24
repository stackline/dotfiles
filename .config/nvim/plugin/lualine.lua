local ok, lualine = pcall(require, 'lualine')
if not ok then
  print('lualine.nvim is not loaded.')
  return
end

local function find_git_root(path)
  local dir = vim.fn.isdirectory(path) ~= 0 and path or vim.fn.fnamemodify(path, ':h')
  local git_dir = vim.fs.find('.git', { path = dir, upward = true })[1]
  if git_dir == nil then
    return ''
  end
  return vim.fn.fnamemodify(git_dir, ':h')
end

local function buf_get_filename(self)
  if self.filename == '' then
    return '[No Name]'
  end
  if self.git_root_path == '' then
    return self.filename
  end

  -- NOTE: How to get the relative path
  --
  -- "self.filename" is the value of vim.api.nvim_buf_get_name(0).
  --
  --   ex) /foo/bar/repository_root/baz/hoge.txt
  --
  -- "self.git_root_path" is the parent directory of .git directory.
  --
  --   ex) /foo/bar/repository_root
  --
  -- Cut from "#self.git_root_path + 2" to the end of the path.
  --
  --   ex) /foo/bar/repository_root/baz/hoge.txt
  --                              ^ ^
  --                              | |
  --                              | #self.git_root_path + 2
  --                              |
  --                              #self.git_root_path
  --
  local relative_path = string.sub(self.filename, #self.git_root_path + 2)
  return relative_path
end

local function read_first_line(path)
  local file_handle = io.open(path, 'r')
  if file_handle == nil then
    return nil
  end
  local line = file_handle:read('l')
  file_handle:close()
  return line
end

-- Return the directory of the HEAD file and the directory of the config file.
--
-- Both are usually ".git", but in worktrees and submodules, ".git" is a file
-- that has the path to the actual directory.
--
--   ex) gitdir: /foo/bar/repository_root/.git/worktrees/baz
--
local function find_git_dirs(git_root_path)
  local dot_git = git_root_path .. '/.git'
  local git_dir = (read_first_line(dot_git) or ''):match('^gitdir: (.+)$')
  if git_dir == nil then
    return dot_git, dot_git
  end

  local function resolve(base, path)
    return vim.startswith(path, '/') and path or base .. '/' .. path
  end
  git_dir = resolve(git_root_path, git_dir)

  -- Worktrees share the config file of the main repository.
  local common_dir = read_first_line(git_dir .. '/commondir')
  return git_dir, common_dir and resolve(git_dir, common_dir) or git_dir
end

local function buf_get_repository_name(self)
  if self.git_root_path == '' then
    return ''
  end

  -- Extract the repository name from the URL of origin.
  local _, config_dir = find_git_dirs(self.git_root_path)
  local file_handle = io.open(config_dir .. '/config', 'r')
  if file_handle ~= nil then
    local section
    for line in file_handle:lines() do
      section = line:match('^%[(.+)%]$') or section
      local url = section == 'remote "origin"' and line:match('^%s*url%s*=%s*(.-)%s*$')
      if url then
        file_handle:close()
        return (url:gsub('/+$', ''):gsub('%.git$', ''):match('[^/:]+$')) or ''
      end
    end
    file_handle:close()
  end

  -- Without origin, use the directory name.
  return vim.fs.basename(self.git_root_path)
end

local function buf_get_branch_name(self)
  if self.git_root_path == '' then
    return ''
  end

  -- ### Format of HEAD file
  --
  -- HEAD refers to a specific branch => ref: refs/heads/any_branch_name
  -- HEAD refers to a specific commit => any_commit_hash
  --
  local head_dir = find_git_dirs(self.git_root_path)
  local head_info = read_first_line(head_dir .. '/HEAD') or ''
  return head_info:match('^ref: refs/heads/(.+)$') or head_info:sub(1, 7)
end

local function init(buf_filename)
  local obj = {}
  obj.filename = buf_filename
  obj.git_root_path = find_git_root(buf_filename)
  obj.buf_get_filename = buf_get_filename
  obj.buf_get_repository_name = buf_get_repository_name
  obj.buf_get_branch_name = buf_get_branch_name
  return obj
end

local M = { init = init }

-- Run once after reading a file to a buffer.
local group_id = vim.api.nvim_create_augroup('MyLuaLineGroup', {})
vim.api.nvim_create_autocmd({ 'BufNewFile', 'BufReadPost' }, {
  group = group_id,
  pattern = { "*" },
  callback = function()
    local m = M.init(vim.api.nvim_buf_get_name(0))
    local bufnr = vim.api.nvim_get_current_buf()
    -- NOTE: Passing an extra argument "self" by using the colon operator.
    -- ref. https://www.lua.org/pil/16.html
    vim.b[bufnr].buf_filename = m:buf_get_filename()
    vim.b[bufnr].buf_repository = m:buf_get_repository_name()
    vim.b[bufnr].buf_branch = m:buf_get_branch_name()
  end
})

local nvim_web_devicons = require 'nvim-web-devicons'

-- ref. Default configuration
-- https://github.com/nvim-lualine/lualine.nvim#default-configuration
lualine.setup {
  sections = {
    -- Default: lualine_b = {'branch', 'diff', 'diagnostics'},
    lualine_b = { 'b:buf_repository', 'b:buf_branch', 'b:lsp_mode', 'diagnostics' },
    -- Default: lualine_c = {'filename'},
    lualine_c = { '' },
  },
  tabline = {
    lualine_a = {
      {
        'tabs',
        -- NOTE: Override "max_length" option to avoid omitting the file name of
        -- tab component.
        max_length = vim.o.columns,
        mode = 2,
        -- NOTE: Perhaps the tabline color scheme changed in the commit below,
        -- so I specified a color close to the color before the commit.
        --
        -- ref. https://github.com/EdenEast/nightfox.nvim/commit/9df01a3fb3d41e1e388ded7a34fe97a19146a283
        tabs_color = {
          active   = { fg = '#131a24', bg = '#719cd6' },
          inactive = { fg = '#131a24', bg = '#71839b' },
        },

        -- ref. https://github.com/nvim-lualine/lualine.nvim#tabs-component-options
        fmt = function(name, context)
          -- Show the icon if an icon exists for the given file.
          -- NOTE: The third argument is a setting to return the default icon
          -- if there is no matching icon.
          local icon = nvim_web_devicons.get_icon(name, nil, { default = true })

          -- Show + if buffer is modified in tab.
          local buflist = vim.fn.tabpagebuflist(context.tabnr)
          local winnr = vim.fn.tabpagewinnr(context.tabnr)
          local bufnr = buflist[winnr]
          local mod = vim.fn.getbufvar(bufnr, '&mod')

          return icon .. ' ' .. name .. (mod == 1 and ' +' or '')
        end
      },
    },
    lualine_b = {},
    lualine_c = {},
    lualine_x = { 'b:buf_filename' },
    lualine_y = {},
    lualine_z = {},
  },
  -- winbar = {},
  -- inactive_winbar = {},
}

-- lspsaga.nvim displays breadcrumbs on the winbar,
-- so lualine doesn't display anything on the winbar.
-- ref: https://github.com/nvim-lualine/lualine.nvim?tab=readme-ov-file#disabling-lualine
lualine.hide({
  place = {'winbar'},
  unhide = false,
})
