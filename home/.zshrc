# Dedupe PATH/FPATH (first occurrence wins) so the prepends below and nested
# shells do not pile up duplicate entries.
typeset -U path fpath

# Source the cached stdout of an init generator: `<name> <bin> <cmd...>`.
# Regenerates when <bin> is newer than the cache (or the cache is missing);
# no-op when <bin> is not installed. Avoids re-running generators every shell.
_dotfiles_cache_source() {
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles/$1.zsh" bin=$2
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

# Homebrew env — must run for every interactive shell (including Cursor Agent,
# which returns early below). .zprofile alone is not enough: non-login terminals
# skip it, and macOS path_helper puts /etc/paths (/usr/bin) ahead of
# /etc/paths.d/homebrew.
# `brew shellenv` costs ~25-60 ms and its output is static per prefix, so it is
# cached (.zprofile reads the same cache). Skipped when brew already precedes
# /usr/bin; the cache is generated with a bare PATH because brew prints nothing
# when it already leads.
() {
  local prefix
  for prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
    [[ -x $prefix/bin/brew ]] || continue
    [[ $HOMEBREW_PREFIX == $prefix ]] \
      && (( ${path[(i)$prefix/bin]} < ${path[(i)/usr/bin]} )) && return
    _dotfiles_cache_source "brew_shellenv${prefix//\//_}" "$prefix/bin/brew" \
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

# history
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS

# command auto-correction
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

export LANG=en_US.UTF-8
export VISUAL=nvim
export EDITOR=$VISUAL

# pipx / atuin binaries (atuin shell init is below)
path=("$HOME/.atuin/bin" "$HOME/.local/bin" $path)

# fnm. `fnm env` mints a unique FNM_MULTISHELL_PATH per shell, so the full
# eval cannot be cached. Create the multishell symlink here (builtins, no
# forks) and cache only the static exports + use-on-cd hook. Falls back to the
# full `fnm env` when there is no default alias yet or the cache cannot be
# written.
if (( $+commands[fnm] )); then
  () {
    local default="${FNM_DIR:-$HOME/.local/share/fnm}/aliases/default"
    local multi="${XDG_STATE_HOME:-$HOME/.local/state}/fnm_multishells/$$"
    if [[ -e $default || -L $default ]]; then
      zmodload -F zsh/files b:zf_mkdir b:zf_ln
      zf_mkdir -p "${multi:h}"
      zf_ln -sfn "$default" "$multi"
      export FNM_MULTISHELL_PATH=$multi
      path=("$multi/bin" $path)
      # PATH / MULTISHELL lines are dropped from the cache — set above.
      _dotfiles_cache_source fnm_static "${commands[fnm]}" sh -c \
        "fnm env --use-on-cd --shell zsh | grep -Ev '^export (PATH|FNM_MULTISHELL_PATH)='" \
        && return
    fi
    eval "$(fnm env --use-on-cd --shell zsh)"
  }
fi

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun / deno / pnpm
export BUN_INSTALL="$HOME/.bun"
export DENO_INSTALL="$HOME/.deno"
export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
path=("$PNPM_HOME" "$DENO_INSTALL/bin" "$BUN_INSTALL/bin" $path)

# open buffer line in editor
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^x^e' edit-command-line

# zoxide / atuin: cache generated init (safe — output is static per binary)
export _ZO_DOCTOR=0
_dotfiles_cache_source zoxide_init "${commands[zoxide]}" zoxide init zsh
_dotfiles_cache_source atuin_init "${commands[atuin]}" atuin init zsh

# Oh My Posh. Do not cache `init` stdout: with
# async:true it is a precmd wrapper that sources
# ~/.cache/oh-my-posh/init.<hash>.zsh written as a side effect. Caching the
# wrapper leaves a stale path after that file is pruned (precmd:source: no
# such file). Oh-my-posh already caches the heavy script itself.
if (( $+commands[oh-my-posh] )); then
  eval "$(oh-my-posh init zsh --config "${HOME}/.config/ohmyposh/catppuccin.omp.json")"
fi

# >>> machine_setup schedule hook >>>
[ -f "$HOME/.machine_setup/schedule_hook.sh" ] && . "$HOME/.machine_setup/schedule_hook.sh"
# <<< machine_setup schedule hook <<<

export GITHUB_PACKAGES_TOKEN=$(gh auth token)
# Claude Code's github plugin sends this as its MCP bearer token.
export GITHUB_PERSONAL_ACCESS_TOKEN=$GITHUB_PACKAGES_TOKEN
