return {
  "greggh/claude-code.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim", -- Required for git operations
  },
  config = function()
    require("claude-code").setup({
      -- No global checktime autocmds / 1s timer that silently reload buffers changed on disk
      refresh = { enable = false },
    })
    -- setup() forces autoread on globally; turn it back off so external edits prompt (W11)
    vim.o.autoread = false
  end
}