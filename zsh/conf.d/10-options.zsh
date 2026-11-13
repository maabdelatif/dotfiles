setopt histignorealldups sharehistory

# Use emacs keybindings even if our EDITOR is set to vi
bindkey -e

HISTSIZE=50000
SAVEHIST=50000
HISTFILE=~/.zsh_history

typeset -U path
path=("$HOME/.local/bin" "$HOME/bin" $path)
