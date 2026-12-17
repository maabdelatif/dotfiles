-- Plugin manager setup. Every plugin, lazy.nvim included, runs at the exact commit
-- recorded in lazy-lock.json. Nothing is fetched or updated in the background.
local uv = vim.uv or vim.loop
local lockpath = vim.fn.stdpath("config") .. "/lazy-lock.json"

---@return table<string, {branch: string, commit: string}>
local function read_lock()
  local f = io.open(lockpath, "r")
  if not f then return {} end
  local ok, lock = pcall(vim.json.decode, f:read("*a"))
  f:close()
  return ok and type(lock) == "table" and lock or {}
end
local lock = read_lock()

local function is_sha(s)
  return type(s) == "string" and #s == 40 and s:match("^%x+$") ~= nil
end

local function die(msg, detail)
  vim.api.nvim_echo({
    { msg .. "\n", "ErrorMsg" },
    { detail or "", "WarningMsg" },
    { "\nPress any key to exit..." },
  }, true, {})
  vim.fn.getchar()
  os.exit(1)
end

-- Bootstrap lazy.nvim at its pinned commit, not at whatever a branch points to today.
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not uv.fs_stat(lazypath) then
  local pin = lock["lazy.nvim"] and lock["lazy.nvim"].commit
  if not is_sha(pin) then
    die("lazy-lock.json has no pinned commit for lazy.nvim; refusing to install it unpinned.")
  end
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--no-checkout", lazyrepo, lazypath })
  if vim.v.shell_error == 0 then
    out = vim.fn.system({ "git", "-C", lazypath, "-c", "advice.detachedHead=false", "checkout", "--detach", pin })
  end
  if vim.v.shell_error ~= 0 then
    vim.fn.delete(lazypath, "rf") -- don't leave a half-installed, unpinned copy behind
    die("Failed to install lazy.nvim at " .. pin .. ":", out)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Make sure to setup `mapleader` and `maplocalleader` before
-- loading lazy.nvim so that mappings are correct.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Plugins that have no pinned commit in lazy-lock.json. They are neither installed nor loaded.
local unpinned = {}

require("lazy").setup({
  spec = {
    { import = "plugins" },
  },
  defaults = {
    -- A plugin runs only if lazy-lock.json pins it to a full commit SHA. Without this,
    -- a plugin missing from the lockfile would be installed at its branch's latest commit.
    cond = function(plugin)
      local entry = lock[plugin.name]
      if entry and is_sha(entry.commit) then return true end
      unpinned[plugin.name] = true
      return false
    end,
  },
  -- colorscheme that will be used when installing plugins.
  install = { colorscheme = { "habamax" } },
  -- No background update checks: no periodic `git fetch` of every plugin, no update
  -- notifications. Updating is always a deliberate `:Lazy update` plus a lockfile commit.
  checker = { enabled = false },
  change_detection = { notify = false },
  local_spec = false, -- no project .lazy.lua
  -- Plugins can't add specs, dependencies or build steps through their own
  -- lazy.lua / pkg.json / rockspec; everything that gets installed is listed in lua/plugins/.
  pkg = { enabled = false },
  rocks = { enabled = false },
  -- Built-in plugins that fetch over the network or unpack archives.
  -- ("zipPlugin" is the name before Neovim 0.13, "zip" the name since.)
  performance = {
    rtp = {
      disabled_plugins = {
        "netrwPlugin", "tarPlugin", "zipPlugin", "zip", "gzip", "net", "spellfile", "tutor", "rplugin",
      },
    },
  },
})

-- After startup, report plugins that are unpinned or not at their pinned commit
-- (for example after pulling a new lazy-lock.json and not running `:Lazy restore`).
vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  once = true,
  callback = function()
    local msgs = {}
    local names = vim.tbl_keys(unpinned)
    if #names > 0 then
      table.sort(names)
      table.insert(msgs, "Not loaded, no pinned commit in lazy-lock.json: " .. table.concat(names, ", ")
        .. "\nAdd a reviewed 40-character commit SHA for each to lazy-lock.json.")
    end
    local ok, drift = pcall(function()
      local Git = require("lazy.manage.git")
      local found = {}
      for name, plugin in pairs(require("lazy.core.config").plugins) do
        local entry = lock[name]
        local info = entry and plugin._.installed and not plugin._.is_local and Git.info(plugin.dir)
        if info and info.commit ~= entry.commit then
          table.insert(found, ("%s (installed %s, pinned %s)"):format(name, info.commit:sub(1, 8), entry.commit:sub(1, 8)))
        end
      end
      table.sort(found)
      return found
    end)
    if not ok then
      table.insert(msgs, "Could not compare installed plugins with lazy-lock.json: " .. tostring(drift))
    elseif #drift > 0 then
      table.insert(msgs, "Not at the pinned commit: " .. table.concat(drift, ", ")
        .. "\nRun :Lazy restore to check out the commits in lazy-lock.json.")
    end
    if #msgs > 0 then
      vim.notify(table.concat(msgs, "\n"), vim.log.levels.WARN, { title = "Plugin pins" })
    end
  end,
})
