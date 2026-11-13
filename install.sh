#!/usr/bin/env bash
# Symlink these dotfiles into $HOME. Safe to re-run: existing files are moved
# to ~/.dotfiles-backup/<timestamp>/ before being replaced.
#
#   ./install.sh               link configs + fetch zsh plugins
#   ./install.sh --packages    also install zsh/tmux/neovim/etc. via the system package manager
#   ./install.sh --dry-run     show what would happen
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
DRY_RUN=0
PACKAGES=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --packages) PACKAGES=1 ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

install_zsh_plugins() {
  local dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins" repo name
  info "zsh plugins -> $dir"
  run mkdir -p "$dir"
  while read -r repo; do
    [[ -z "$repo" || "$repo" == \#* ]] && continue
    name="${repo##*/}"
    if [[ -d "$dir/$name" ]]; then
      echo "  ok      $name"
    else
      run git clone --depth=1 --quiet "https://github.com/$repo.git" "$dir/$name"
      echo "  cloned  $name"
    fi
  done < "$DOTFILES/zsh/plugins.txt"
}

(( PACKAGES )) && install_packages

info "Linking configs"
link zsh/zshenv     "$HOME/.zshenv"
link zsh/zshrc      "$HOME/.zshrc"
link zsh/.zshrc.local "$HOME/.zshrc.local"
link tmux/tmux.conf "$HOME/.tmux.conf"
link nvim           "${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

install_zsh_plugins

host="$(hostname -s 2>/dev/null || hostname)"
info "Done."
echo "  Per-machine config (committed):   zsh/hosts/$host.zsh, tmux/hosts/$host.conf"
echo "  Private config (not committed):   ~/.tmux.local.conf, nvim/lua/local.lua"
[[ "${SHELL##*/}" == zsh ]] || echo "  Make zsh your login shell:  chsh -s \"\$(command -v zsh)\""
