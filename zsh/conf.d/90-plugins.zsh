# Plugins are listed in zsh/plugins.txt and cloned by install.sh.
ZSH_PLUGIN_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"

[[ -f ~/.fzf.zsh ]] && source ~/.fzf.zsh

for repo in ${(f)"$(grep -v '^#' "$DOTFILES/zsh/plugins.txt")"}; do
  name="${repo##*/}"
  [[ -f "$ZSH_PLUGIN_DIR/$name/$name.zsh" ]] && source "$ZSH_PLUGIN_DIR/$name/$name.zsh"
done
unset repo name

# Pull the latest version of every plugin.
zsh-plugins-update() {
  local d
  for d in "$ZSH_PLUGIN_DIR"/*(/N); do
    echo "updating ${d:t}" && git -C "$d" pull --ff-only --quiet
  done
}
