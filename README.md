# dotfiles

zsh, tmux and Neovim config shared across laptops. Files live in this repo and
are symlinked into `$HOME`, so editing either side edits the same file.

## New laptop

```sh
git clone <your-remote>/dotfiles.git ~/workspace/dotfiles
cd ~/workspace/dotfiles
./install.sh --packages   # installs zsh tmux neovim git fzf ripgrep, then links
chsh -s "$(command -v zsh)"   # if zsh isn't already your shell
```

Then open `nvim` once; lazy.nvim installs the plugins pinned in `nvim/lazy-lock.json`.

`./install.sh` is safe to re-run. Anything already at a target path is moved to
`~/.dotfiles-backup/<timestamp>/` first. Use `--dry-run` to preview.

## What goes where

| Repo path            | Linked to          |
|----------------------|--------------------|
| `zsh/zshenv`         | `~/.zshenv`        |
| `zsh/zshrc`          | `~/.zshrc`         |
| `zsh/.zshrc.local`   | `~/.zshrc.local`   |
| `tmux/tmux.conf`     | `~/.tmux.conf`     |
| `nvim/`              | `~/.config/nvim`   |

```
zsh/
  conf.d/*.zsh        shared config, loaded in name order (options, completion, prompt, aliases, plugins)
  plugins.txt         zsh plugins (GitHub owner/name), cloned by install.sh
  hosts/<host>.zsh    settings for one machine only
tmux/
  tmux.conf
  hosts/<host>.conf   settings for one machine only
assets/
  luffy.txt           ANSI-art banner printed at zsh startup
nvim/
  init.lua, lua/config/, lua/plugins/   (one file per plugin spec)
  lazy-lock.json      pinned plugin versions; commit it to keep laptops in sync
```

## Per-machine settings

Three layers, most general first:

1. **Shared**: everything in the repo. `zsh/.zshrc.local` holds personal zsh
   setup (prompt, toolchains, aliases) and is loaded last, so it can override
   `conf.d/`. It is committed, so keep secrets out of it.
2. **Per host, committed**: `zsh/hosts/<host>.zsh` and `tmux/hosts/<host>.conf`,
   where `<host>` is the output of `hostname -s`. See the `example.*` files.
3. **Private, never committed**: `~/.tmux.local.conf`, `nvim/lua/local.lua`
   (gitignored).

## Everyday use

```sh
dots                     # cd to this repo (alias)
git pull && ./install.sh # pick up changes on another laptop
zsh-plugins-update       # update zsh plugins
```

- Reload tmux config: `prefix` + `r`
- Update nvim plugins: `:Lazy sync`, then commit `nvim/lazy-lock.json`
- Add a nvim plugin: new file in `nvim/lua/plugins/` returning a lazy.nvim spec
- Add a zsh plugin: add a line to `zsh/plugins.txt`, re-run `./install.sh`
