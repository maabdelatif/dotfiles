return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      -- Install parsers for your languages
      require("nvim-treesitter").install({ "lua", "vim", "vimdoc", "query", "go", "python" })

      -- Enable Tree-sitter highlighting for supported filetypes
      vim.api.nvim_create_autocmd("FileType", {
        callback = function()
          pcall(vim.treesitter.start)
        end,
      })
    end,
  },
}

