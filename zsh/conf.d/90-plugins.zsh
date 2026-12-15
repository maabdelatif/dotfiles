# Plugins are listed, pinned to a commit, in zsh/plugins.txt and fetched by install.sh.
ZSH_PLUGIN_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"

[[ -f ~/.fzf.zsh ]] && source ~/.fzf.zsh

for line in ${(f)"$(grep -v '^[[:space:]]*#' "$DOTFILES/zsh/plugins.txt")"}; do
  repo="${line%%[[:space:]]*}"
  [[ -z "$repo" ]] && continue
  name="${repo##*/}"
  [[ -f "$ZSH_PLUGIN_DIR/$name/$name.zsh" ]] && source "$ZSH_PLUGIN_DIR/$name/$name.zsh"
done
unset line repo name

# Bring every plugin to the commit pinned in plugins.txt (after editing a pin).
zsh-plugins-update() {
  "$DOTFILES/install.sh" --plugins
}
