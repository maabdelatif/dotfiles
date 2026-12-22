# dotfiles

zsh, tmux, Neovim and Ghostty config shared across laptops. Files live in this repo and
are symlinked into `$HOME`, so editing either side edits the same file.

## New laptop

```sh
git clone <your-remote>/dotfiles.git ~/workspace/dotfiles
cd ~/workspace/dotfiles
./install.sh --packages   # installs zsh tmux neovim git fzf ripgrep, a C compiler and a
                          # clipboard tool, plus pinned gopls/dlv if Go is installed; then links
chsh -s "$(command -v zsh)"   # if zsh isn't already your shell
```

Then open `nvim` once; lazy.nvim installs the plugins pinned in `nvim/lazy-lock.json`.
The config needs Neovim 0.11+; `install.sh` warns if the installed one is older
(distro packages often are). The release tarball in `/opt/nvim-linux-x86_64` goes first on PATH.

`./install.sh` is safe to re-run. Anything already at a target path is moved to
`~/.dotfiles-backup/<timestamp>/` first. Use `--dry-run` to preview.

## What goes where

| Repo path            | Linked to          |
|----------------------|--------------------|
| `zsh/zshenv`         | `~/.zshenv`        |
| `zsh/zshrc`          | `~/.zshrc`         |
| `tmux/tmux.conf`     | `~/.tmux.conf`     |
| `nvim/`              | `~/.config/nvim`   |
| `ghostty/config`     | `~/.config/ghostty/config` |
| `ghostty/hosts/<host>.ghostty` | `~/.config/ghostty/host.ghostty` |
| `keyd/*.conf`        | `/etc/keyd/` (copied, not linked; only with `--keyd`) |

```
zsh/
  conf.d/*.zsh        shared config, loaded in name order (options, completion, prompt, aliases,
                      80-personal.zsh for personal setup, plugins)
  plugins.txt         zsh plugins (GitHub owner/name + pinned commit SHA), fetched by install.sh
  hosts/<host>.zsh    settings for one machine only
tmux/
  tmux.conf
  hosts/<host>.conf   settings for one machine only
assets/
  luffy.txt           ANSI-art banner printed at zsh startup
nvim/
  init.lua, lua/config/, lua/plugins/   (one file per plugin spec)
  lazy-lock.json      pinned plugin versions; commit it to keep laptops in sync
ghostty/
  config              shared terminal config
  hosts/<host>.ghostty  settings for one machine only (font size, keyd-specific keybinds)
keyd/
  default.conf        macOS-style modifiers for every keyboard
  koorui.conf         same layout for the KOORUI 60% in its Mac mode (matched by USB id)
```

## Per-machine settings

Three layers, most general first:

1. **Shared**: everything in the repo. `zsh/conf.d/80-personal.zsh` holds personal
   zsh setup (prompt, toolchains, aliases) and loads after the other `conf.d/`
   files it overrides. It is committed, so keep secrets out of it.
2. **Per host, committed**: `zsh/hosts/<host>.zsh`, `tmux/hosts/<host>.conf` and
   `ghostty/hosts/<host>.ghostty`,
   where `<host>` is the output of `hostname -s`. See the `example.*` files.
3. **Private, never committed**: `~/.zshrc.local` (secrets, tokens; not in the
   repo and loaded last), `~/.tmux.local.conf`, `nvim/lua/local.lua` (gitignored),
   `~/.config/ghostty/local.ghostty`.

## Everyday use

```sh
dots                     # cd to this repo (alias)
git pull && ./install.sh # pick up changes on another laptop
zsh-plugins-update       # bring zsh plugins to the commits pinned in plugins.txt
```

- Reload tmux config: `prefix` + `r`
- Reload Ghostty config: `ctrl+shift+,` (`cmd+shift+,` on macOS). A new
  `ghostty/hosts/<host>.ghostty` needs `./install.sh` once to link it.
- nvim plugins only run at the commit pinned in `nvim/lazy-lock.json`; nothing checks for or
  fetches updates in the background. On start nvim warns if an installed plugin is not at its pin.
- After pulling a changed `lazy-lock.json`: `:Lazy restore`
- Update nvim plugins: `:Lazy update`, read the changes (`:Lazy log`), then commit `nvim/lazy-lock.json`
- Add a nvim plugin: new file in `nvim/lua/plugins/` returning a lazy.nvim spec, **and** an entry in
  `nvim/lazy-lock.json` with the branch and a reviewed 40-character commit SHA. A plugin without
  a pin is not installed or loaded.
- Language servers only start in trusted workspaces: `:LspTrust` in a buffer of the project, or
  `vim.g.lsp_trusted_dirs = { "~/workspace" }` in `nvim/lua/local.lua` to trust everything below a directory.
- Add or upgrade a zsh plugin: review the code, put `owner/name <commit-sha>` in
  `zsh/plugins.txt` (`git ls-remote --tags <url>` lists release commits), then run
  `zsh-plugins-update`. Plugins run in every shell, so they are never fetched unpinned.
- Upgrade gopls or dlv: change the version in `GO_TOOLS` in `install.sh`, then
  `./install.sh --packages`.
- keyd (Linux): edit `keyd/*.conf` here, then `./install.sh --keyd` copies them into
  `/etc/keyd` with sudo and reloads keyd. keyd runs as root, so its config is root-owned
  copies rather than symlinks to files you can edit. If you change `/etc/keyd` directly,
  copy it back into the repo. Panic exit: Backspace + Escape + Enter.
- nvm loads the first time you run `nvm`; until then the newest installed node
  matching `~/.nvm/alias/default` is on PATH.

CI (`.github/workflows/check.yml`) runs shellcheck on `install.sh` and the git hooks,
and syntax-checks the zsh and Lua files. `.githooks/pre-commit` runs the same checks on
staged files before each commit (`./install.sh` enables it via `core.hooksPath`); a linter
that isn't installed locally is skipped with a note, since CI still runs it. Skip the hook
once with `git commit --no-verify`.
