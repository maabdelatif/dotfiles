return {
  'nvim-telescope/telescope.nvim',
  dependencies = { 'nvim-lua/plenary.nvim' },
  opts = { defaults = { history = false } }, -- don't persist search prompts to disk
  keys = {
    { '<leader>ff', '<cmd>Telescope find_files<cr>', desc = 'Find files' },
    { '<leader>fg', '<cmd>Telescope live_grep<cr>', desc = 'Live grep (search text)' },
    { '<leader>fb', '<cmd>Telescope buffers<cr>', desc = 'Find open buffers' },
    { '<leader>fh', '<cmd>Telescope help_tags<cr>', desc = 'Search help tags' },
  },
}

