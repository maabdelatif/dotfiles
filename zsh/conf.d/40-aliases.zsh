alias vim=nvim
alias vi=nvim
alias t='tmux new-session -A -s main'

# -G hides the group column on GNU ls
if [[ $OSTYPE == linux* ]]; then
  alias ll="ls -a -l --block-size=MB -G --color --group-directories-first"
elif command -v gls >/dev/null; then
  alias ll="gls -a -l -G --color --group-directories-first"
else
  alias ll='ls -lah'
fi

# Jump to the dotfiles repo
alias dots='cd "$DOTFILES"'
