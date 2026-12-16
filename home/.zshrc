# Cache `cmd` stdout and source it. Regenerate when $bin is newer than the
# cache (or the cache is missing). Avoids re-running init generators every
# interactive shell.
_dotfiles_cache_source() {
  local cache=$1 bin=$2
  shift 2
  [[ -n $bin && -x $bin ]] || return 0
  if [[ ! -s $cache || $bin -nt $cache ]]; then
    mkdir -p "${cache:h}"
    "$@" >|"$cache" || {
      rm -f "$cache"
      return 1
    }
  fi
  source "$cache"
}

# Homebrew PATH — must run for every interactive shell (including Cursor Agent,
# which returns early below). .zprofile alone is not enough: non-login terminals
# skip it, and macOS path_helper puts /etc/paths (/usr/bin) ahead of
# /etc/paths.d/homebrew.
# `brew shellenv` costs ~25-60 ms and its output is static per prefix, so it is
# cached. Like brew itself, do nothing when bin + sbin already lead PATH; the
# cache is generated with a bare PATH because brew prints nothing otherwise.
() {
  local prefix
  for prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
    [[ -x $prefix/bin/brew ]] || continue
    [[ $path[1] == $prefix/bin && $path[2] == $prefix/sbin ]] && return
    _dotfiles_cache_source \
      "${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/brew_shellenv${prefix//\//_}.zsh" \
      "$prefix/bin/brew" \
      env PATH=/usr/bin:/bin "$prefix/bin/brew" shellenv zsh \
      || eval "$("$prefix/bin/brew" shellenv)"
    return
  done
}

# Cursor Agent tool shells: skip interactive config (keychain, prompt, plugins).
# Heavy rc loading breaks command-completion detection and can leave the CLI
# unable to exit cleanly.
# https://forum.cursor.com/t/guide-fix-cursor-agent-terminal-hangs-caused-by-zshrc/107260
if [[ -n "$CURSOR_AGENT" ]]; then
  unfunction _dotfiles_cache_source
  return
fi

# load identity. Fast path (~10 ms): reuse the agent keychain recorded for this
# host when it is alive and already holds a key. Otherwise run keychain
# (~130 ms) — --quick skips when the agent already holds a key; --eval points
# this shell at keychain's agent (not e.g. macOS launchd's empty sock).
() {
  local env=~/.keychain/${HOST}-sh
  [[ -r $env ]] && source "$env"
  [[ -S $SSH_AUTH_SOCK ]] && ssh-add -l &>/dev/null && return
  eval "$(keychain --quiet add --eval --quick ~/.ssh/id_rsa)"
}

# history (replaces oh-my-zsh defaults)
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS

# command auto-correction (was OMZ ENABLE_CORRECTION="true")
setopt correct
alias bun='nocorrect bun'

# zcomet plugin manager
if [[ ! -f ~/.zcomet/bin/zcomet.zsh ]]; then
  command git clone https://github.com/agkozak/zcomet.git ~/.zcomet/bin
fi
source ~/.zcomet/bin/zcomet.zsh

# plugins
# order matters: completions feed compinit; fzf-tab must load after compinit but
# before the widget-wrapping plugins; zsh-syntax-highlighting must come last.
zcomet load zsh-users/zsh-completions

# Docker Desktop (macOS) ships CLI completions here; no-op on WSL.
[[ -d "$HOME/.docker/completions" ]] && fpath=("$HOME/.docker/completions" $fpath)

zcomet compinit

zcomet load Aloxaf/fzf-tab
zcomet load zsh-users/zsh-autosuggestions
zcomet load zsh-users/zsh-syntax-highlighting

# user aliases / functions / environment
for f in ~/.config/zsh/*.zsh(N); do
  source "$f"
done

# customize auto suggestions
export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#82909b"

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi
export VISUAL=nvim
export EDITOR=$VISUAL

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.

# added by pipx (https://github.com/cs01/pipx)
export PATH="$HOME/.local/bin:$PATH"

# atuin binary (official installer → ~/.atuin/bin; shell init is below)
export PATH="$HOME/.atuin/bin:$PATH"

# fnm (replaces nvm). `fnm env` mints a unique FNM_MULTISHELL_PATH per shell,
# so the full eval cannot be cached. Recreate the symlink here (cheap) and
# cache only the static exports + use-on-cd hook.
if (( $+commands[fnm] )); then
  () {
    local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles"
    local cache="$cache_dir/fnm_static.zsh"
    local fnm_bin=${commands[fnm]}
    local fnm_dir="${FNM_DIR:-$HOME/.local/share/fnm}"
    local default="$fnm_dir/aliases/default"
    local state="${XDG_STATE_HOME:-$HOME/.local/state}/fnm_multishells"
    local multi="$state/$$_${EPOCHREALTIME//./}"

    mkdir -p "$state"
    if [[ -e $default || -L $default ]]; then
      ln -sfn "$default" "$multi"
    else
      # Fall back to full fnm env when no default alias exists yet.
      eval "$(fnm env --use-on-cd --shell zsh)"
      return
    fi
    export FNM_MULTISHELL_PATH=$multi
    path=("$multi/bin" $path)

    if [[ ! -s $cache || $fnm_bin -nt $cache ]]; then
      mkdir -p "$cache_dir"
      # Drop PATH / MULTISHELL lines — we set those above. Cache-miss still
      # runs fnm once (and leaves one orphan multishell); hits are free.
      fnm env --use-on-cd --shell zsh \
        | grep -Ev '^(export PATH=|export FNM_MULTISHELL_PATH=)' >|"$cache" \
        || {
          rm -f "$cache"
          eval "$(fnm env --use-on-cd --shell zsh)"
          return
        }
    fi
    source "$cache"
  }
fi

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# deno
export DENO_INSTALL="$HOME/.deno"
export PATH="$DENO_INSTALL/bin:$PATH"

# pnpm
export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# open buffer line in editor
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^x^e' edit-command-line

# zoxide / atuin: cache generated init (safe — output is static per binary)
export _ZO_DOCTOR=0
if (( $+commands[zoxide] )); then
  _dotfiles_cache_source \
    "${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/zoxide_init.zsh" \
    "${commands[zoxide]}" \
    zoxide init zsh
fi

if (( $+commands[atuin] )); then
  _dotfiles_cache_source \
    "${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/atuin_init.zsh" \
    "${commands[atuin]}" \
    atuin init zsh
fi

# Oh My Posh (replaces Powerlevel10k). Do not cache `init` stdout: with
# async:true it is a precmd wrapper that sources
# ~/.cache/oh-my-posh/init.<hash>.zsh written as a side effect. Caching the
# wrapper leaves a stale path after that file is pruned (precmd:source: no
# such file). Oh-my-posh already caches the heavy script itself.
if (( $+commands[oh-my-posh] )); then
  eval "$(oh-my-posh init zsh --config "${HOME}/.config/ohmyposh/catppuccin.omp.json")"
fi

unfunction _dotfiles_cache_source
# >>> machine_setup schedule hook >>>
[ -f "$HOME/.machine_setup/schedule_hook.sh" ] && . "$HOME/.machine_setup/schedule_hook.sh"
# <<< machine_setup schedule hook <<<

export GITHUB_PACKAGES_TOKEN=$(gh auth token)
