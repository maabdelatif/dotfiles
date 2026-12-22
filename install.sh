#!/usr/bin/env bash
# Symlink these dotfiles into $HOME. Safe to re-run: existing files are moved
# to ~/.dotfiles-backup/<timestamp>/ before being replaced.
#
#   ./install.sh               link configs + fetch zsh plugins
#   ./install.sh --packages    also install zsh/tmux/neovim/etc. via the system package manager,
#                              plus pinned gopls and dlv if Go is installed
#   ./install.sh --dry-run     show what would happen
#   ./install.sh --plugins     only bring zsh plugins to the commits pinned in zsh/plugins.txt
#   ./install.sh --keyd        also copy keyd/*.conf to /etc/keyd (Linux, uses sudo) and reload keyd
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
DRY_RUN=0
PACKAGES=0
PLUGINS_ONLY=0
KEYD=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --packages) PACKAGES=1 ;;
    --plugins) PLUGINS_ONLY=1 ;;
    --keyd) KEYD=1 ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
run()  { if (( DRY_RUN )); then echo "  [dry-run] $*"; else "$@"; fi; }

# link <path in repo> <target path>
link() {
  local src="$DOTFILES/$1" dst="$2"
  if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    echo "  ok      $dst"
    return
  fi
  if [[ -e "$dst" || -L "$dst" ]]; then
    echo "  backup  $dst -> $BACKUP_DIR/"
    run mkdir -p "$BACKUP_DIR"
    run mv "$dst" "$BACKUP_DIR/"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  echo "  linked  $dst -> $src"
}

install_packages() {
  local pkgs=(zsh tmux neovim git fzf ripgrep curl)
  # treesitter parsers and codediff.nvim are compiled locally: they need a C compiler and make.
  # Linux also needs a clipboard tool for tmux copy-mode and the pbcopy/pbpaste aliases.
  local linux_extra=(xclip)
  [[ -n "${WAYLAND_DISPLAY:-}" ]] && linux_extra+=(wl-clipboard)
  if command -v brew >/dev/null; then
    xcode-select -p >/dev/null 2>&1 || echo "  note: run 'xcode-select --install' for a C compiler" >&2
  elif command -v apt-get >/dev/null; then
    pkgs+=(build-essential "${linux_extra[@]}")
  elif command -v dnf >/dev/null; then
    pkgs+=(gcc make "${linux_extra[@]}")
  elif command -v pacman >/dev/null; then
    pkgs+=(base-devel "${linux_extra[@]}")
  fi
  info "Installing packages: ${pkgs[*]}"
  if command -v brew >/dev/null; then
    run brew install "${pkgs[@]}"
  elif command -v apt-get >/dev/null; then
    run sudo apt-get update && run sudo apt-get install -y "${pkgs[@]}"
  elif command -v dnf >/dev/null; then
    run sudo dnf install -y "${pkgs[@]}"
  elif command -v pacman >/dev/null; then
    run sudo pacman -S --needed --noconfirm "${pkgs[@]}"
  else
    echo "  no supported package manager found; install manually: ${pkgs[*]}" >&2
  fi
}

# The nvim config uses vim.lsp.enable and nvim-treesitter's main branch: Neovim 0.11+.
# Distro packages are often older, so say so instead of failing inside nvim later.
NVIM_MIN_MINOR=11
check_nvim_version() {
  local v minor
  if ! command -v nvim >/dev/null; then
    echo "  warning: nvim not found; install Neovim 0.$NVIM_MIN_MINOR or newer" >&2
    return
  fi
  v="$(nvim --version | sed -n '1s/^NVIM v//p')"
  minor="$(cut -d. -f2 <<<"$v")"
  if [[ "${v%%.*}" == 0 && "${minor:-0}" -lt $NVIM_MIN_MINOR ]]; then
    echo "  warning: nvim $v is too old (need 0.$NVIM_MIN_MINOR+). Install the release tarball to" >&2
    echo "           /opt/nvim-linux-x86_64 (https://github.com/neovim/neovim/releases); zsh puts it first on PATH." >&2
  else
    echo "  ok      nvim $v"
  fi
}

# Go tools the nvim config uses (LSP and debugger), pinned like everything else.
# To upgrade: review the release notes, then change the version here.
GO_TOOLS=(
  golang.org/x/tools/gopls@v0.24.0
  github.com/go-delve/delve/cmd/dlv@v1.27.2
)
install_go_tools() {
  if ! command -v go >/dev/null; then
    echo "  skip    gopls/dlv: go is not installed" >&2
    return
  fi
  info "Go tools -> $(go env GOPATH)/bin"
  local t
  for t in "${GO_TOOLS[@]}"; do
    run go install "$t"
    echo "  pinned  $t"
  done
}

# Each plugin is fetched at the exact commit pinned in zsh/plugins.txt, never
# at whatever its default branch holds, so upstream changes need a reviewed pin bump.
install_zsh_plugins() {
  local dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins" repo ref name d
  info "zsh plugins -> $dir"
  run mkdir -p "$dir"
  while read -r repo ref _; do
    [[ -z "$repo" || "$repo" == \#* ]] && continue
    if [[ ! "$ref" =~ ^[0-9a-f]{40}$ ]]; then
      echo "  error   $repo: needs a full 40-character commit SHA in zsh/plugins.txt" >&2
      exit 1
    fi
    name="${repo##*/}"
    d="$dir/$name"
    if [[ -d "$d/.git" && "$(git -C "$d" rev-parse HEAD 2>/dev/null)" == "$ref" ]]; then
      echo "  ok      $name @ ${ref:0:12}"
      continue
    fi
    if [[ ! -d "$d/.git" ]]; then
      run git init --quiet "$d"
      run git -C "$d" remote add origin "https://github.com/$repo.git"
    fi
    run git -C "$d" fetch --quiet --depth=1 origin "$ref"
    run git -C "$d" -c advice.detachedHead=false checkout --quiet --detach "$ref"
    echo "  pinned  $name @ ${ref:0:12}"
  done < "$DOTFILES/zsh/plugins.txt"
}

# Use the repo's tracked hooks (.githooks/pre-commit lints staged files like CI does).
enable_git_hooks() {
  info "Git hooks -> .githooks"
  if ! git -C "$DOTFILES" rev-parse --git-dir >/dev/null 2>&1; then
    echo "  skip    $DOTFILES is not a git checkout" >&2
    return
  fi
  if [[ "$(git -C "$DOTFILES" config --get core.hooksPath || true)" == .githooks ]]; then
    echo "  ok      core.hooksPath"
    return
  fi
  run git -C "$DOTFILES" config core.hooksPath .githooks
  echo "  set     core.hooksPath .githooks"
}

# keyd runs as root and its command() action runs shell commands as root, so its
# config is copied (root-owned) rather than symlinked to a file this user can edit.
install_keyd() {
  local src dst changed=0 keyd_bin
  info "keyd -> /etc/keyd"
  if [[ "$(uname -s)" != Linux ]]; then
    echo "  skip    keyd is Linux-only" >&2
    return
  fi
  # Debian/Ubuntu ship the binary as keyd.rvaiya (another package owns the name keyd).
  keyd_bin="$(command -v keyd.rvaiya || command -v keyd || true)"
  [[ -n "$keyd_bin" ]] || echo "  note: keyd is not installed (https://github.com/rvaiya/keyd)" >&2
  for src in "$DOTFILES"/keyd/*.conf; do
    dst="/etc/keyd/${src##*/}"
    if [[ -f "$dst" ]] && cmp -s "$src" "$dst"; then
      echo "  ok      $dst"
      continue
    fi
    if [[ -e "$dst" ]]; then
      echo "  backup  $dst -> $BACKUP_DIR/keyd/"
      run mkdir -p "$BACKUP_DIR/keyd"
      run cp "$dst" "$BACKUP_DIR/keyd/"
    fi
    run sudo install -D -m 644 -o root -g root "$src" "$dst"
    echo "  copied  $dst"
    changed=1
  done
  # /etc/keyd files not in the repo are left alone; list them so they don't go unnoticed.
  for dst in /etc/keyd/*.conf; do
    [[ -e "$dst" && ! -e "$DOTFILES/keyd/${dst##*/}" ]] && echo "  extra   $dst (not in repo, left as is)"
  done
  if (( changed )) && [[ -n "$keyd_bin" ]]; then
    run sudo "$keyd_bin" reload
    echo "  reloaded keyd"
  fi
}

# Print the distro ID from /etc/os-release (e.g. ubuntu), or nothing if it is missing.
# It is read in a subshell so its variables don't leak into this script.
os_id() {
  [[ -r /etc/os-release ]] || return 0
  # The file only exists at run time and differs per machine, so shellcheck can't follow it.
  # shellcheck source=/dev/null
  (. /etc/os-release && echo "${ID:-}")
}

# Ubuntu: Ctrl+Cmd+Space opens the emoji picker, as on macOS. With the keyd layout
# that is physical Ctrl+Alt+Space, which arrives as Super+Ctrl+Space. The hotkey is
# added to IBus's list, so the default Ctrl+Alt+. keeps working.
EMOJI_HOTKEY='<Super><Control>space'
setup_emoji_hotkey() {
  local current=""
  [[ "$(os_id)" == ubuntu ]] || return 0
  info "Emoji picker hotkey (Ubuntu)"
  if ! command -v gsettings >/dev/null || ! current="$(gsettings get org.freedesktop.ibus.panel.emoji hotkey 2>/dev/null)"; then
    echo "  skip    IBus emoji settings not found" >&2
    return
  fi
  if [[ "$current" == *"'$EMOJI_HOTKEY'"* ]]; then
    echo "  ok      $EMOJI_HOTKEY"
    return
  fi
  # Append to the existing list: ['a', 'b'] -> ['a', 'b', 'new'], or @as [] -> ['new'].
  if [[ "$current" == *"'"* ]]; then
    current="${current%]}, '$EMOJI_HOTKEY']"
  else
    current="['$EMOJI_HOTKEY']"
  fi
  run gsettings set org.freedesktop.ibus.panel.emoji hotkey "$current"
  echo "  set     $EMOJI_HOTKEY"
}

# Ubuntu: Cmd+Shift+3 captures the screen and Cmd+Shift+4/5 open the screenshot
# tool, as on macOS. With the keyd layout Cmd sends Ctrl, so these arrive as
# Ctrl+Shift+3/4/5. Each is added to GNOME's list, so Print keeps working.
SCREENSHOT_HOTKEYS=(
  'screenshot <Shift><Control>3'
  'show-screenshot-ui <Shift><Control>4'
  'show-screenshot-ui <Shift><Control>5'
)
setup_screenshot_hotkeys() {
  local schema=org.gnome.shell.keybindings entry key hotkey current
  [[ "$(os_id)" == ubuntu ]] || return 0
  info "Screenshot hotkeys (Ubuntu)"
  if ! command -v gsettings >/dev/null || ! gsettings get "$schema" show-screenshot-ui >/dev/null 2>&1; then
    echo "  skip    GNOME Shell keybindings not found" >&2
    return
  fi
  for entry in "${SCREENSHOT_HOTKEYS[@]}"; do
    key="${entry%% *}" hotkey="${entry#* }"
    current="$(gsettings get "$schema" "$key")"
    if [[ "$current" == *"'$hotkey'"* ]]; then
      echo "  ok      $key $hotkey"
      continue
    fi
    # Append to the existing list: ['a', 'b'] -> ['a', 'b', 'new'], or @as [] -> ['new'].
    if [[ "$current" == *"'"* ]]; then
      current="${current%]}, '$hotkey']"
    else
      current="['$hotkey']"
    fi
    run gsettings set "$schema" "$key" "$current"
    echo "  set     $key $hotkey"
  done
}

if (( PLUGINS_ONLY )); then
  install_zsh_plugins
  exit 0
fi

if (( PACKAGES )); then
  install_packages
  install_go_tools
fi

info "Linking configs"
link zsh/zshenv     "$HOME/.zshenv"
link zsh/zshrc      "$HOME/.zshrc"
# ~/.zshrc.local is private and stays out of the repo. Older versions of this
# script linked it to a tracked file; drop that link so secrets can't land in git.
if [[ -L "$HOME/.zshrc.local" && "$(readlink "$HOME/.zshrc.local")" == "$DOTFILES/"* ]]; then
  run rm "$HOME/.zshrc.local"
  echo "  removed $HOME/.zshrc.local (old link into the repo; that config is now zsh/conf.d/80-personal.zsh)"
fi
link tmux/tmux.conf "$HOME/.tmux.conf"
link nvim           "${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

host="$(hostname -s 2>/dev/null || hostname)"
ghostty_dir="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty"
link ghostty/config "$ghostty_dir/config"
# Ghostty can't read the hostname itself, so link this machine's file to a fixed
# name that ghostty/config includes. Drop a link left over from an old hostname.
if [[ -f "$DOTFILES/ghostty/hosts/$host.ghostty" ]]; then
  link "ghostty/hosts/$host.ghostty" "$ghostty_dir/host.ghostty"
elif [[ -L "$ghostty_dir/host.ghostty" ]]; then
  run rm "$ghostty_dir/host.ghostty"
  echo "  removed $ghostty_dir/host.ghostty (no ghostty/hosts/$host.ghostty)"
fi

install_zsh_plugins
enable_git_hooks

(( KEYD )) && install_keyd

setup_emoji_hotkey
setup_screenshot_hotkeys

info "Checking Neovim"
check_nvim_version

# ghostty/config uses Monaco. macOS ships it; it is Apple's font, so the repo
# doesn't carry a copy. Elsewhere, say so: Ghostty falls back to its default font.
if [[ "$(uname -s)" != Darwin ]] && command -v fc-list >/dev/null && ! fc-list : family | grep -qx 'Monaco'; then
  echo "  note: Monaco font not installed; Ghostty will use its default font." >&2
  echo "        Install it into ~/.local/share/fonts to match macOS." >&2
fi

info "Done."
echo "  Per-machine config (committed):   zsh/hosts/$host.zsh, tmux/hosts/$host.conf, ghostty/hosts/$host.ghostty"
echo "  Private config (not committed):   ~/.zshrc.local, ~/.tmux.local.conf, nvim/lua/local.lua,"
echo "                                    ~/.config/ghostty/local.ghostty"
[[ "${SHELL##*/}" == zsh ]] || echo "  Make zsh your login shell:  chsh -s \"\$(command -v zsh)\""
