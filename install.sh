#!/usr/bin/env bash
# Symlink these dotfiles into $HOME. Safe to re-run: existing files are moved
# to ~/.dotfiles-backup/<timestamp>/ before being replaced.
#
#   ./install.sh               link configs + fetch zsh plugins
#   ./install.sh --packages    also install zsh/tmux/neovim/etc. via the system package manager
#   ./install.sh --dry-run     show what would happen
#   ./install.sh --plugins     only bring zsh plugins to the commits pinned in zsh/plugins.txt
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
DRY_RUN=0
PACKAGES=0
PLUGINS_ONLY=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --packages) PACKAGES=1 ;;
    --plugins) PLUGINS_ONLY=1 ;;
    -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

if (( PLUGINS_ONLY )); then
  install_zsh_plugins
  exit 0
fi

(( PACKAGES )) && install_packages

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

# ghostty/config uses Monaco. macOS ships it; elsewhere install the bundled copy.
if [[ "$(uname -s)" != Darwin ]] && command -v fc-list >/dev/null && ! fc-list : family | grep -qx 'Monaco'; then
  info "Installing Monaco font"
  run mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
  run cp "$DOTFILES/assets/fonts/Monaco.ttf" "${XDG_DATA_HOME:-$HOME/.local/share}/fonts/"
  run fc-cache -f >/dev/null
fi

install_zsh_plugins

info "Done."
echo "  Per-machine config (committed):   zsh/hosts/$host.zsh, tmux/hosts/$host.conf, ghostty/hosts/$host.ghostty"
echo "  Private config (not committed):   ~/.zshrc.local, ~/.tmux.local.conf, nvim/lua/local.lua,"
echo "                                    ~/.config/ghostty/local.ghostty"
[[ "${SHELL##*/}" == zsh ]] || echo "  Make zsh your login shell:  chsh -s \"\$(command -v zsh)\""
