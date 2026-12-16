typeset -U path

# Homebrew — put /opt/homebrew/bin ahead of /usr/bin (brew doctor PATH warning).
# Reads the `brew shellenv` cache that .zshrc maintains (saves ~40 ms per login
# shell); evals brew directly until that cache exists or after a brew update.
() {
  local prefix cache
  for prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
    [[ -x $prefix/bin/brew ]] || continue
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/brew_shellenv${prefix//\//_}.zsh"
    if [[ -s $cache && ! $prefix/bin/brew -nt $cache ]]; then
      source "$cache"
    else
      eval "$("$prefix/bin/brew" shellenv)"
    fi
    return
  done
}

# Docker Desktop CLI (macOS). No-op when the dir is absent (WSL/Linux).
[[ -d "$HOME/.docker/bin" ]] && path+=("$HOME/.docker/bin")

path=("$HOME/.local/bin" $path)
