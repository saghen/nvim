local utils = require('tuque.utils')
local map = utils.map

---------------
-- agent
utils.pack_add_dev({
  { src = 'https://github.com/saghen/blink.lib', version = 'vim-async' },
  'https://github.com/saghen/otto.nvim',
  'https://github.com/saghen/otto-remote.nvim',
})
require('otto').setup({})
-- TODO: needs cargo build --release, automatic builds not setup yet
-- require('otto-remote').setup()

map('n', '=', '<cmd>Otto<cr>', { desc = 'Find session' })
map('n', '<leader>af', '<cmd>Otto<cr>', { desc = 'Find session' })
map('n', '<leader>an', '<cmd>Otto new<cr>', { desc = 'New Pi session' })
map('n', '<leader>ar', '<cmd>Otto resume<cr>', { desc = 'Resume session' })
map({ 'n', 'x' }, '<leader>as', ':Otto send<cr>', { desc = 'Send to agent' })

-- buffer history skips otherwise, due to being prompt type
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'otto',
  callback = function(ev) vim.b[ev.buf].buffer_history = true end,
})
