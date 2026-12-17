-- Core Neovim hardening. require("config.hardening") at the very top of init.lua.

-- 1. Remote-plugin providers you don't use: never probe python3/node/ruby/perl.
for _, p in ipairs({ "python3", "node", "ruby", "perl" }) do
  vim.g["loaded_" .. p .. "_provider"] = 0
end

-- 2. No modelines (option-setting comments inside files). EditorConfig still handles indentation.
vim.o.modeline = false
--    No project-local config either (.nvim.lua, .nvimrc, .exrc). Off by default; keep it off.
vim.o.exrc = false

-- 3. ShaDa (the file that carries state between sessions) never stores register
--    contents, so yanked text such as a password or token isn't written to disk.
--    Marks, jumps and command/search history are still kept. Global variables are not.
vim.o.shada = "'100,<0,s0,h,r/tmp/,r/private/"

-- 4. Keep secrets off disk: no swap/undo/backup files for sensitive files, and a
--    session that opened one doesn't write ShaDa at all (no history, no marks).
local sensitive = {
  ".env", ".env.*", "*.env", ".envrc", "*.pem", "*.key", "*.p12", "*.pfx", "*.jks", "*.kdbx",
  "*.tfvars", "*.tfvars.json", "*.tfstate", "*.tfstate.backup", "*kubeconfig*", "*credentials*", "*secret*",
  ".vault-token", ".netrc", ".npmrc", ".pypirc", ".git-credentials",
  "id_rsa*", "id_ed25519*", "id_ecdsa*",
  "*/.ssh/*", "*/.aws/*", "*/.kube/*", "*/.gnupg/*", "*/.docker/config.json",
  "*/.config/gh/*", "*/.config/gcloud/*", "*/.config/op/*", "*/.azure/*",
}
vim.opt.backupskip:append(sensitive)
local group = vim.api.nvim_create_augroup("user.sensitive", { clear = true })
vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
  group = group,
  pattern = sensitive,
  callback = function(ev)
    vim.bo[ev.buf].swapfile = false
    vim.bo[ev.buf].undofile = false
    vim.g.user_sensitive_seen = true
  end,
})
vim.api.nvim_create_autocmd("VimLeavePre", {
  group = group,
  callback = function()
    if vim.g.user_sensitive_seen then
      vim.o.shada = "" -- skip writing ShaDa this session; earlier sessions' data is kept
    end
  end,
})
