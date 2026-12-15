# Personal zsh setup, shared by every machine. Committed to git, so no
# secrets here: put those in ~/.zshrc.local, which is not in the repo.

export GPG_TTY=$(tty)

# Stop your shell from overwriting the tab title
DISABLE_AUTO_TITLE="true"

# Enable Ctrl-x-e to edit command line
autoload -U edit-command-line
# Emacs style
zle -N edit-command-line
bindkey '^xe' edit-command-line
bindkey '^x^e' edit-command-line
bindkey '^H' backward-kill-word

#ZSH prompt
# Turn off the adam1 theme first, otherwise its precmd hook rewrites PS1.
prompt off
PS1="%K{green}%n@%m %20<…<%1~%<< %#%k "

## History
# Do not put commands in history if they start with a space
setopt HIST_IGNORE_SPACE
# Do not put duplicate items in history
setopt HIST_IGNORE_DUPS


# Only where Go was installed from the tarball; elsewhere (e.g. Homebrew) go finds its own root.
[[ -d /usr/local/go ]] && export GOROOT="/usr/local/go"

# Basic Path Includes.
# Must come _after_ GOROOT is set.
typeset -U path PATH
path_items=()
[[ -d $GOROOT ]] && path_items+=("$GOROOT/bin")
# `go install` tools (gopls, dlv) that Neovim needs
[[ -d ${GOPATH:-$HOME/go}/bin ]] && path_items+=("${GOPATH:-$HOME/go}/bin")
# Neovim installed from the release tarball (Linux)
[[ -d /opt/nvim-linux-x86_64/bin ]] && path_items+=(/opt/nvim-linux-x86_64/bin)
path_items+=(/usr/local/bin /usr/local/sbin)

for i in "${path_items[@]}"; do
  path+=("$i")
done
unset path_items i

# Ubuntu specific
if [[ $OSTYPE == linux* ]]; then
  alias pbcopy='xclip -selection clipboard'
  alias pbpaste='xclip -selection clipboard -o'
fi
# alias code="code --disable-gpu"

# pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
if command -v pyenv >/dev/null; then
  eval "$(pyenv init -)"
  eval "$(pyenv virtualenv-init -)"
  export CLOUDSDK_PYTHON=$(pyenv which python3)
  export CLOUDSDK_PYTHON_SITEPACKAGES=1
fi

export GOOGLE_APPLICATION_CREDENTIALS=~/.config/gcloud/application_default_credentials.json

export DOCKER_HOST=unix:///var/run/docker.sock

# pnpm
export PNPM_HOME="$HOME/.local/share/pnpm"
case ":$PATH:" in
  ":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# Custom commands
alias update-python-packages="pip3 list --outdated | tail -n +3 | awk '{print \$1;}' | xargs -I {} pip3 install --upgrade --user {}"

# Hook into shell
if [[ -o interactive ]] && command -v direnv >/dev/null; then
  eval "$(direnv hook zsh)"
fi

### ctrl+arrows
bindkey "\e[1;5C" forward-word
bindkey "\e[1;5D" backward-word

[[ -r $DOTFILES/assets/luffy.txt ]] && echo -e "$(<"$DOTFILES/assets/luffy.txt")"
echo "I heard the news that you are planning, to shoot me out of a canon, I heard the piledriver waltz, it woke me up this morning"
if [[ $OSTYPE == linux* ]]; then
  alias ll="ls -a -l --block-size=MB -G --color --group-directories-first"
elif command -v gls >/dev/null; then
  alias ll="gls -a -l -G --color --group-directories-first"
fi

# Trust these devices once manually if needed; running bluetoothctl here
# starts a slow external process on every shell startup.
# bluetoothctl trust 74:45:CE:30:AB:38
# bluetoothctl trust 14:3F:A6:E2:44:3B
