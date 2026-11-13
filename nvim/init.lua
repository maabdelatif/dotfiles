require("config.lazy")
vim.cmd.colorscheme("tokyonight")
vim.cmd.highlight({ "Normal", "guibg=NONE" })
vim.cmd.highlight({ "Normal", "ctermbg=NONE" })

-- Machine-local overrides: lua/local.lua (gitignored)
if vim.uv.fs_stat(vim.fn.stdpath("config") .. "/lua/local.lua") then
  require("local")
end
