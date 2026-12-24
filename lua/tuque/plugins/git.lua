local map = require('tuque.utils').map

vim.pack.add({
  'https://github.com/nvim-lua/plenary.nvim',
  'https://github.com/NeogitOrg/neogit',
})

-- magit
map('n', '<leader>g', '<cmd>Neogit kind=replace<cr>', { desc = 'Open Neogit' })
require('neogit').setup({
  -- hides the hints at the top of the status buffer
  disable_hint = true,
  -- don't scope persisted settings on a per-project basis
  use_per_project_settings = false,
  -- the time after which an output console is shown for slow running commands
  console_timeout = 4000,
  auto_show_console = false, -- TODO: breaks the UI for some reason
  -- graph like https://github.com/rbong/vim-flog
  graph_style = 'unicode',

  commit_editor = { kind = 'split' },
  popup = { kind = 'split' },
  log_view = { kind = 'replace' },
  mappings = {
    status = { ['-'] = false },
    commit_editor = { ['<enter>'] = 'Submit', ['<backspace>'] = 'Abort' },
    commit_editor_I = { ['<c-s>'] = 'Submit' },
  },
})

-- diff
require('tuque.utils').pack_add_dev({
  'https://github.com/saghen/blink.lib',
  'https://github.com/saghen/blink.diff',
})

require('blink.diff').setup({})
require('blink.diff.integrations.neogit').setup()

map('n', '<leader>dl', '<cmd>BlinkDiff -- %<cr>', { desc = 'Diff current file' })
map('n', '<leader>da', '<cmd>BlinkDiff<cr>', { desc = 'Diff all' })
map('n', '<leader>df', function()
  require('blink.diff.sources.git').open(
    { untracked = true, title = { 'Changes' } },
    nil,
    function(view) view:pick_file() end
  )
end, { desc = 'Pick changed file' })
