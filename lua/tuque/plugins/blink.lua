require('tuque.utils').pack_add_dev({
  { src = 'https://github.com/saghen/blink.lib', version = 'vim-async' },
  'https://github.com/saghen/blink.indent',
  'https://github.com/saghen/blink.pairs',
  { src = 'https://github.com/saghen/blink.cmp', version = 'in-process-lsp' },
  'https://github.com/saghen/blink.tree',
})

require('blink.indent').setup({ dedent_scoped_filetypes = true })

require('blink.pairs').build({ dev = true })
require('blink.pairs').setup({})

require('blink.cmp').build({ dev = true })
require('blink.cmp').setup({
  keymap = {
    preset = 'super-tab',
    ['<C-g>'] = { 'accept', 'fallback' },
    ['<C-d>'] = { 'select_next', 'fallback' },
    ['<C-c>'] = { 'select_prev', 'fallback' },
  },
  appearance = { nerd_font_variant = 'normal' },
  signature = { enabled = true },
  cmdline = { enabled = false },
})

require('blink.tree').build({ dev = true })
require('blink.tree').setup({})
require('tuque.utils').map('n', '<leader>e', '<cmd>BlinkTree focus<cr>', { desc = 'File tree' })
require('tuque.utils').map('n', '<leader>E', '<cmd>BlinkTree reveal<cr>', { desc = 'Reveal in file tree' })
vim.api.nvim_set_hl(0, 'BlinkTreeNormal', { bg = vim.g.colors.mantle })
vim.api.nvim_set_hl(0, 'BlinkTreeNormalNC', { bg = vim.g.colors.mantle })
vim.api.nvim_set_hl(0, 'BlinkTreeEndOfBuffer', { bg = vim.g.colors.mantle })
