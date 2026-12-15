# Ignore duplicates anywhere in history, and commands typed with a leading space.
setopt histignorealldups sharehistory histignorespace

# Use emacs keybindings even if our EDITOR is set to vi
bindkey -e

HISTSIZE=50000
SAVEHIST=50000
HISTFILE=~/.zsh_history

typeset -U path
path=("$HOME/.local/bin" "$HOME/bin" $path)
