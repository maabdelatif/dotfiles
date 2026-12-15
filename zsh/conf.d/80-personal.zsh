# Personal zsh setup, shared by every machine. Committed to git, so no
# secrets here: put those in ~/.zshrc.local, which is not in the repo.

export GPG_TTY=$(tty)

# Enable Ctrl-x-e to edit command line
autoload -U edit-command-line
# Emacs style
zle -N edit-command-line
bindkey '^xe' edit-command-line
bindkey '^x^e' edit-command-line
bindkey '^H' backward-kill-word

### ctrl+arrows
bindkey "\e[1;5C" forward-word
bindkey "\e[1;5D" backward-word

# Only where Go was installed from the tarball; elsewhere (e.g. Homebrew) go finds its own root.
[[ -d /usr/local/go ]] && export GOROOT="/usr/local/go"

# Tools installed by hand go at the front of PATH, so a distro package of the
# same tool (an older apt neovim or golang) can't shadow them.
typeset -U path PATH
path_items=()
# Neovim installed from the release tarball (Linux)
[[ -d /opt/nvim-linux-x86_64/bin ]] && path_items+=(/opt/nvim-linux-x86_64/bin)
[[ -n $GOROOT && -d $GOROOT/bin ]] && path_items+=("$GOROOT/bin")
# `go install` tools (gopls, dlv) that Neovim needs
[[ -d ${GOPATH:-$HOME/go}/bin ]] && path_items+=("${GOPATH:-$HOME/go}/bin")
path=($path_items $path /usr/local/bin /usr/local/sbin)
unset path_items

# Ubuntu specific
if [[ $OSTYPE == linux* ]]; then
  alias pbcopy='xclip -selection clipboard'
  alias pbpaste='xclip -selection clipboard -o'
fi

# pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && path=("$PYENV_ROOT/bin" $path)
if command -v pyenv >/dev/null; then
  eval "$(pyenv init -)"
  if [[ -d $PYENV_ROOT/plugins/pyenv-virtualenv ]] || command -v pyenv-virtualenv-init >/dev/null; then
    eval "$(pyenv virtualenv-init -)"
  fi
  # The shim picks the pyenv version when gcloud runs, without a `pyenv which` per shell.
  export CLOUDSDK_PYTHON="$PYENV_ROOT/shims/python3"
  export CLOUDSDK_PYTHON_SITEPACKAGES=1
fi

# pnpm
export PNPM_HOME="$HOME/.local/share/pnpm"
case ":$PATH:" in
  ":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

# nvm: loading nvm.sh costs ~0.7s per shell. Put the default node on PATH
# directly and load nvm itself the first time `nvm` is run.
export NVM_DIR="$HOME/.nvm"
if [[ -s $NVM_DIR/nvm.sh ]]; then
  _nvm_load() {
    unfunction nvm _nvm_load 2>/dev/null
    . "$NVM_DIR/nvm.sh"
    [[ -s $NVM_DIR/bash_completion ]] && . "$NVM_DIR/bash_completion"
  }
  nvm() { _nvm_load; nvm "$@"; }
  # alias/default holds a version prefix such as "22" or "v22.23.3": use the
  # newest installed match. Aliases like "node" or "lts/*" need nvm itself.
  _nvm_default=
  [[ -r $NVM_DIR/alias/default ]] && _nvm_default=$(<$NVM_DIR/alias/default)
  _nvm_default=${_nvm_default#v}
  _nvm_bins=($NVM_DIR/versions/node/v${_nvm_default}(|.*)/bin(N/nOn))
  if [[ $_nvm_default == [0-9]* ]] && (( $#_nvm_bins )); then
    path=($_nvm_bins[1] $path)
  else
    _nvm_load
  fi
  unset _nvm_default _nvm_bins
fi

# Hook into shell
if [[ -o interactive ]] && command -v direnv >/dev/null; then
  eval "$(direnv hook zsh)"
fi

# Banner: only on a real terminal, and only in the shell you'll use (inside
# tmux, or where there's no tmux to start), never in `zsh -i -c` output.
if [[ -t 1 && -z $ZSH_EXECUTION_STRING ]] && { [[ -n $TMUX ]] || (( ! $+commands[tmux] )); }; then
  [[ -r $DOTFILES/assets/luffy.txt ]] && echo -e "$(<"$DOTFILES/assets/luffy.txt")"
  echo "I heard the news that you are planning, to shoot me out of a canon, I heard the piledriver waltz, it woke me up this morning"
fi
