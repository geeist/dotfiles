# Homebrew: load its environment first, so that the PATH entries added later
# in this file (fnm's Node, rustup, Bun) come before /opt/homebrew/bin.
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv zsh)"
fi

# Path to your Oh My Zsh installation
export ZSH="$HOME/.oh-my-zsh"

# Plugins
plugins=(
  git
  brew
  macos
  docker
  kubectl
  terraform
  aws
  zsh-autosuggestions
  zsh-syntax-highlighting
)

# zsh-completions is not a plugin in the list above: as a plugin, it adds its
# src folder to fpath after compinit, so compinit never sees the completions.
# Its README says to add the folder here, before Oh My Zsh runs compinit.
fpath+=("${ZSH_CUSTOM:-$ZSH/custom}/plugins/zsh-completions/src")

# Load Oh My Zsh
source $ZSH/oh-my-zsh.sh

# ============================================================================
# DEVELOPMENT ENVIRONMENT SETUP
# ============================================================================
# Go development
export GOPATH="$HOME/go"
export GOBIN="$GOPATH/bin"
export PATH="$PATH:$GOBIN"

# Rust: Homebrew's rustup is keg-only, so its proxies (cargo, rustc,
# rust-analyzer, ...) are not linked. They follow a project's rust-toolchain.toml.
if [[ -d /opt/homebrew/opt/rustup/bin ]]; then
  export PATH="/opt/homebrew/opt/rustup/bin:$PATH"
fi

# Bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# fnm (Node version manager)
if command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env --use-on-cd --shell zsh)"
fi

# User commands: some apps and tools put their commands here
export PATH="$PATH:$HOME/.local/bin"

# Colima docker socket (for tools that ignore docker contexts, e.g. testcontainers).
# Only when Colima is installed and DOCKER_HOST is not set: a Mac without the dev
# group, or with Docker Desktop, keeps its own Docker setup.
if [[ -z ${DOCKER_HOST:-} ]] && command -v colima >/dev/null 2>&1; then
  export DOCKER_HOST="unix://$HOME/.colima/default/docker.sock"
  # Path testcontainers bind-mounts into the Ryuk reaper container; Colima's host
  # socket is not at /var/run/docker.sock, but Ryuk expects that path inside.
  export TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE="/var/run/docker.sock"
fi

# Advanced docker functions
dockershell() {
  local container=${1:-$(docker ps --format "{{.Names}}" | head -1)}
  if [ -n "$container" ]; then
    echo "🐚 Entering container: $container"
    docker exec -it "$container" /bin/bash || docker exec -it "$container" /bin/sh
  else
    echo "❌ No running containers found"
  fi
}

dockerlogs() {
  local container=${1:-$(docker ps --format "{{.Names}}" | head -1)}
  if [ -n "$container" ]; then
    docker logs -f "$container"
  else
    echo "❌ No running containers found"
  fi
}

# Enhanced kubernetes functions
kubeshell() {
  local pod=${1:-$(kubectl get pods -o name | head -1 | cut -d/ -f2)}
  if [ -n "$pod" ]; then
    echo "🐚 Entering pod: $pod"
    kubectl exec -it "$pod" -- /bin/bash || kubectl exec -it "$pod" -- /bin/sh
  else
    echo "❌ No pods found"
  fi
}

# ============================================================================
# ENVIRONMENT VARIABLES - Optimized for 2025
# ============================================================================

# Terminal and color support
export TERM='xterm-256color'
export COLORTERM='truecolor'

# Pager: bat, also for man pages
export MANPAGER="bat --language man --style plain"
export PAGER="bat --style plain"

# Development
export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_AUTO_UPDATE=1

# History configuration - Enhanced
export HISTSIZE=50000
export SAVEHIST=50000
export HISTFILE="$HOME/.zsh_history"
setopt HIST_FIND_NO_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_VERIFY
setopt SHARE_HISTORY
setopt EXTENDED_HISTORY
setopt HIST_EXPIRE_DUPS_FIRST

# ============================================================================
# FZF INTEGRATION
# ============================================================================

# Enhanced FZF setup if available
if command -v fzf &>/dev/null; then
  # Key bindings
  [ -f ~/.fzf.zsh ] && source ~/.fzf.zsh

  # Custom functions using fzf
  # _fzf_pick TYPE PREVIEW: one folder (d) or file (f) below the current folder,
  # from fd, else from find. One picker: Escape gives nothing, not a second picker.
  _fzf_pick() {
    if command -v fd >/dev/null 2>&1; then
      fd --type "$1" | fzf --preview "$2"
    else
      find . -mindepth 1 -type "$1" 2>/dev/null | fzf --preview "$2"
    fi
  }

  fcd() {
    local dir
    dir=$(_fzf_pick d 'eza --tree --level=2 {}') && [[ -n $dir ]] && cd "$dir"
  }

  # Opens the file in $VISUAL, else in Zed or VS Code, else in $EDITOR.
  fcode() {
    local file editor=${VISUAL:-}
    if [[ -z $editor ]]; then
      if command -v zed >/dev/null 2>&1; then editor=zed
      elif command -v code >/dev/null 2>&1; then editor=code
      else editor=${EDITOR:-vi}
      fi
    fi
    file=$(_fzf_pick f 'bat --color=always {}') && [[ -n $file ]] && ${=editor} "$file"
  }

  # Git integration with fzf
  fgco() {
    local branch
    branch=$(git branch --all | grep -v HEAD | sed "s/.* //" | sed "s#remotes/[^/]*/##" | sort -u | fzf) && git checkout "$branch"
  }

  # Process killer with fzf
  fkill() {
    local pid
    pid=$(ps -ef | sed 1d | fzf -m | awk '{print $2}')
    if [ "x$pid" != "x" ]; then
      echo $pid | xargs kill -${1:-9}
    fi
  }
fi

# ============================================================================
# ATUIN - shell history search
# ============================================================================

# Loaded after fzf, so that Atuin's Ctrl-R binding wins. Homebrew installs Atuin
# (core group). The guard lets a machine without Atuin start with no error.
if command -v atuin &>/dev/null; then
  eval "$(atuin init zsh)"
fi

# ============================================================================
# STARSHIP
# ============================================================================

eval "$(starship init zsh)"


# ============================================================================
# LOAD EXTERNAL CONFIGURATIONS
# ============================================================================

# `if`, not `[[ ]] &&`: a missing file then gives status 0, so `reload` (source
# ~/.zshrc) does not fail on a Mac without ~/.zshrc.work.

# Load aliases from separate file
if [[ -f "$HOME/.config/zsh/aliases.sh" ]]; then source "$HOME/.config/zsh/aliases.sh"; fi

# Load local customizations if they exist
if [[ -f ~/.zshrc.local ]]; then source ~/.zshrc.local; fi

# Load any work-specific configurations
if [[ -f ~/.zshrc.work ]]; then source ~/.zshrc.work; fi
