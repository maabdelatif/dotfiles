-- Workspace trust for language servers.
-- A language server reads the whole project and runs the project's toolchain on it
-- (gopls runs `go list`, which can download modules and toolchains). So a server only
-- starts in a workspace you have trusted:
--   * `:LspTrust` trusts the workspace of the current buffer (remembered in
--     stdpath("state")/lsp-trusted-roots, one path per line; delete a line to untrust), or
--   * `vim.g.lsp_trusted_dirs = { "~/workspace" }` in lua/local.lua trusts everything below a directory.
local M = {}

local store = vim.fn.stdpath("state") .. "/lsp-trusted-roots"
local trusted ---@type table<string, boolean>?
local warned = {} ---@type table<string, boolean>

local function real(path)
  return vim.uv.fs_realpath(vim.fs.normalize(path))
end

local function load()
  if trusted then return trusted end
  trusted = {}
  local f = io.open(store, "r")
  if f then
    for line in f:lines() do
      if line ~= "" then trusted[line] = true end
    end
    f:close()
  end
  return trusted
end

---@param dir string
---@return boolean
function M.is_trusted(dir)
  local root = real(dir)
  if not root then return false end
  if load()[root] then return true end
  local dirs = vim.g.lsp_trusted_dirs
  for _, d in ipairs(type(dirs) == "table" and dirs or {}) do
    local base = type(d) == "string" and real(d)
    if base and (root == base or vim.startswith(root, base .. "/")) then return true end
  end
  return false
end

---@param dir string
---@return string? root, string? err
function M.trust(dir)
  local root = real(dir)
  if not root or vim.fn.isdirectory(root) == 0 then return nil, "not a directory: " .. dir end
  if not load()[root] then
    vim.fn.mkdir(vim.fs.dirname(store), "p")
    local f, err = io.open(store, "a")
    if not f then return nil, err end
    f:write(root, "\n")
    f:close()
    vim.uv.fs_chmod(store, 384) -- 0600
    trusted[root] = true
  end
  return root
end

--- Make server `name` start only in trusted workspaces. Call before vim.lsp.enable(name).
---@param name string
function M.gate(name)
  local base = vim.lsp.config[name] or {}
  local orig, markers = base.root_dir, base.root_markers
  vim.lsp.config(name, {
    root_dir = function(bufnr, on_dir)
      local function decide(root)
        -- No project root means the server would work on the file's directory.
        local key = root or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr))
        if key == nil or key == "" then return end
        if M.is_trusted(key) then
          vim.b[bufnr].lsp_untrusted_root = nil
          on_dir(root)
          return
        end
        vim.b[bufnr].lsp_untrusted_root = key
        if not warned[name .. "\0" .. key] then
          warned[name .. "\0" .. key] = true
          vim.schedule(function()
            vim.notify(
              ("%s not started: %s is not a trusted workspace.\nRun :LspTrust to trust it."):format(name, key),
              vim.log.levels.WARN,
              { title = "LSP trust" }
            )
          end)
        end
      end
      if type(orig) == "function" then
        orig(bufnr, decide)
      elseif type(orig) == "string" then
        decide(orig)
      else
        decide(markers and vim.fs.root(bufnr, markers) or nil)
      end
    end,
  })
end

vim.api.nvim_create_user_command("LspTrust", function(opts)
  local dir = opts.args ~= "" and opts.args or vim.b.lsp_untrusted_root
  if not dir then
    vim.notify("Nothing to trust for this buffer (pass a directory: :LspTrust <dir>)", vim.log.levels.INFO, { title = "LSP trust" })
    return
  end
  local root, err = M.trust(dir)
  if not root then
    vim.notify("Could not trust " .. dir .. ": " .. tostring(err), vim.log.levels.ERROR, { title = "LSP trust" })
    return
  end
  vim.notify("Trusted " .. root, vim.log.levels.INFO, { title = "LSP trust" })
  -- Re-run filetype detection so enabled servers start in buffers that were held back.
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.b[buf].lsp_untrusted_root and vim.bo[buf].filetype ~= "" then
      vim.api.nvim_exec_autocmds("FileType", { buffer = buf, modeline = false })
    end
  end
end, { nargs = "?", complete = "dir", desc = "Trust a workspace so language servers may start in it" })

return M
