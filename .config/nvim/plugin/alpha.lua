local startify = require('alpha.themes.startify')
-- Replace the default neovim ASCII logo with a simple one-line header.
startify.section.header.val = { 'alpha-nvim' }
require('alpha').setup(startify.config)
