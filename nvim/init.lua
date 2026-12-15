require("config.hardening")
vim.env.VSCODE_DIFF_NO_AUTO_INSTALL = "1"
vim.env.CODEDIFF_WATCHER_NO_AUTO_INSTALL = "1"
require("config.lazy")
vim.cmd.colorscheme("tokyonight")
vim.cmd.highlight({ "Normal", "guibg=NONE" })
vim.cmd.highlight({ "Normal", "ctermbg=NONE" })
vim.opt.number = true
vim.opt.relativenumber = true
-- Soft-wrap long lines (wrap is on by default) at word boundaries, not mid-word
vim.opt.linebreak = true
-- Machine-local overrides: lua/local.lua (gitignored)
if vim.uv.fs_stat(vim.fn.stdpath("config") .. "/lua/local.lua") then
  require("local")
end
