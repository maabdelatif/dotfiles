-- Hardening for nvim-dap + nvim-dap-go.
--   1. .vscode/launch.json goes through Neovim's trust prompt (vim.secure.read)
--      and every config in it must pass a strict allowlist.
--   2. The Go adapter always starts a fresh dlv on 127.0.0.1 and ignores any
--      host/port coming from a config (fixes dap-go's 0.0.0.0 / sticky-port issue).
local M = {}

local notify = function(msg, level)
  vim.notify(msg, level or vim.log.levels.WARN, { title = "DAP safety" })
end

-- Keys a launch.json config may contain. Anything else rejects the config.
local ALLOWED_KEYS = {
  type = true, name = true, request = true, mode = true, program = true,
  args = true, cwd = true, buildFlags = true, env = true,
  stopOnEntry = true, outputMode = true, showLog = true,
  hideSystemGoroutines = true, showGlobalVariables = true, substitutePath = true,
}
-- "exec", "replay", "core", "remote" are deliberately not allowed.
local ALLOWED_MODES = { debug = true, test = true }
-- Placeholders that may appear in program/cwd.
local PATH_VARS = {
  ["${workspaceFolder}"] = true, ["${file}"] = true, ["${fileDirname}"] = true,
  ["${relativeFile}"] = true, ["${relativeFileDirname}"] = true,
}
-- Only these build flags are allowed (no -toolexec, -exec, -overlay, -ldflags, ...).
local ALLOWED_BUILD_FLAGS = { "^%-tags=[%w_,.%-]+$", "^%-race$", "^%-trimpath$" }
-- Env vars that would change how Go builds or how processes load code.
local BLOCKED_ENV = { "^GO", "^CGO_", "^CC$", "^CXX$", "^PATH$", "^DYLD_", "^LD_", "^PKG_CONFIG", "^HOME$" }

local function check_path(p)
  if type(p) ~= "string" then return "must be a string" end
  if p:find("%.%.") then return "'..' not allowed" end
  local lead = p:match("^%${[^}]*}")
  if not lead and (p:sub(1, 1) == "/" or p:sub(1, 1) == "~") then
    return "absolute paths not allowed"
  end
  for var in p:gmatch("%${[^}]*}") do
    if not PATH_VARS[var] then return "placeholder " .. var .. " not allowed" end
  end
end

local function check_build_flags(v)
  local flags
  if type(v) == "string" then
    flags = vim.split(v, "%s+", { trimempty = true })
  elseif type(v) == "table" then
    flags = v
  else
    return "must be a string or list"
  end
  for _, f in ipairs(flags) do
    if type(f) ~= "string" then return "flags must be strings" end
    local ok = false
    for _, pat in ipairs(ALLOWED_BUILD_FLAGS) do
      if f:match(pat) then ok = true break end
    end
    if not ok then return "build flag " .. f .. " not allowed" end
  end
end

local function check_args(v)
  local list = type(v) == "string" and { v } or v
  if type(list) ~= "table" then return "must be a string or list" end
  for _, a in ipairs(list) do
    if type(a) ~= "string" then return "args must be strings" end
    -- ${env:..} would copy your secrets into the debuggee's argv (visible in ps)
    if a:find("%${env:") or a:find("%${command:") then return "placeholder not allowed in args" end
  end
end

local function check_env(v)
  if type(v) ~= "table" then return "must be an object" end
  for k, val in pairs(v) do
    if type(k) ~= "string" or type(val) ~= "string" then return "env must map strings to strings" end
    for _, pat in ipairs(BLOCKED_ENV) do
      if k:match(pat) then return "env var " .. k .. " not allowed" end
    end
    if val:find("%${") then return "placeholders not allowed in env" end
  end
end

---@return boolean ok, string? reason
function M.validate(c)
  if type(c) ~= "table" then return false, "not an object" end
  for k in pairs(c) do
    if not ALLOWED_KEYS[k] then return false, "key '" .. tostring(k) .. "' not allowed" end
  end
  if c.type ~= "go" then return false, "type must be 'go'" end
  if c.request ~= "launch" then return false, "only request='launch' is allowed" end
  if c.mode ~= nil and not ALLOWED_MODES[c.mode] then return false, "mode '" .. tostring(c.mode) .. "' not allowed" end
  local checks = {
    { "program", check_path }, { "cwd", check_path }, { "buildFlags", check_build_flags },
    { "args", check_args }, { "env", check_env },
  }
  for _, chk in ipairs(checks) do
    local key, fn = chk[1], chk[2]
    if c[key] ~= nil then
      local err = fn(c[key])
      if err then return false, key .. ": " .. err end
    end
  end
  for _, key in ipairs({ "name", "outputMode" }) do
    if type(c[key]) == "string" and c[key]:find("%${") then return false, key .. ": placeholders not allowed" end
  end
  return true
end

--- Replacement for nvim-dap's built-in "dap.launch.json" provider.
function M.launch_json_provider()
  local path = vim.fn.getcwd() .. "/.vscode/launch.json"
  if not vim.uv.fs_stat(path) then return {} end
  -- Trust prompt; the decision is tied to the file's hash, so any edit re-prompts.
  local contents = vim.secure.read(path)
  if not contents then return {} end
  local ok, configs = pcall(require("dap.ext.vscode")._load_json, contents)
  if not ok then
    notify("Can't parse launch.json: " .. tostring(configs))
    return {}
  end
  local safe = {}
  for _, c in ipairs(configs) do
    local good, why = M.validate(c)
    if good then
      c.name = "[launch.json] " .. tostring(c.name) -- can't impersonate dap-go's entries
      table.insert(safe, c)
    else
      notify(("Skipped launch.json config %q: %s"):format(tostring(c.name), why))
    end
  end
  return safe
end

--- Go adapter: fresh table every time, dlv bound to loopback, config host/port ignored.
function M.go_adapter(callback, _config)
  callback({
    type = "server",
    port = "${port}",
    executable = {
      command = "dlv",
      args = { "dap", "-l", "127.0.0.1:${port}" },
      detached = true,
    },
    options = { initialize_timeout_sec = 20 },
  })
end

function M.apply(dap)
  dap.providers.configs["dap.launch.json"] = M.launch_json_provider
  dap.adapters.go = M.go_adapter
end

return M
