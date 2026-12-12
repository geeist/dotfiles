#!/bin/zsh
# shellcheck shell=bash

# ============================================================================
# SYSTEM ALIASES
# ============================================================================

# Enhanced directory listing with modern tools.
# eza (0.23) reads file names from stdin when stdin is not a terminal, also without
# --stdin. In a script or an AI agent's shell, an open stdin makes it wait forever,
# and an empty stdin lists nothing. So these commands use eza only when stdin is a
# terminal, else the system ls and tree. They are functions, not aliases, because
# an alias cannot do this check. unalias removes the Oh My Zsh aliases (ls, la, ll).
if command -v eza &>/dev/null; then
  unalias ls la ll tree lt 2>/dev/null
  function ls { if [[ -t 0 ]]; then eza --icons --git --group-directories-first "$@"; else command ls "$@"; fi; }
  function la { if [[ -t 0 ]]; then eza -la --icons --git --group-directories-first "$@"; else command ls -la "$@"; fi; }
  function ll { if [[ -t 0 ]]; then eza -la --icons --git --time-style=long-iso --group-directories-first "$@"; else command ls -la "$@"; fi; }
  function tree { if [[ -t 0 ]]; then eza --tree --icons --git "$@"; else command tree "$@"; fi; }
  function lt { if [[ -t 0 ]]; then eza --tree --level=2 --icons "$@"; else command tree -L 2 "$@"; fi; }
else
  alias ls='ls -G --color=auto'
  alias la='ls -la'
  alias ll='ls -la'
fi

# Quick access to common directories
alias developer='cd ~/Developer'

# System shortcuts
alias reload='source ~/.zshrc && echo "✅ Zsh configuration reloaded"'

# Docker shortcuts with better formatting
alias dps='docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
alias dpa='docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
alias di='docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}\t{{.CreatedAt}}"'
alias dv='docker volume ls'
alias dn='docker network ls'
alias drmi='docker rmi'
alias dstop='docker stop $(docker ps -q)'
alias dclean='docker system prune -f'
alias dcleanall='docker system prune -a -f'

# Docker Compose shortcuts
alias dc='docker compose'
alias dcu='docker compose up'
alias dcud='docker compose up -d'
alias dcd='docker compose down'
alias dcb='docker compose build'
alias dcl='docker compose logs'
alias dcr='docker compose restart'

# Colima lifecycle
alias cs='colima start'
alias cstop='colima stop'
alias cstat='colima status'

# Claude Code
# Start a cockpit orchestrator in this Herdr tab: the topic is the space's name ("cockpit": all open topics).
# The tab is renamed "orchestrator", so the cockpit's SessionStart hook re-briefs it after /clear and compaction.
# It runs the newest Opus model at effort xhigh; --fable runs the newest Fable model instead.
claudeorch() {
  local cockpit="$HOME/Developer/cockpit" model=opus brief tab
  while (( $# )); do
    case $1 in
      --fable) model=fable ;;
      *) echo "claudeorch: unknown option $1 (usage: claudeorch [--fable])" >&2; return 2 ;;
    esac
    shift
  done
  brief=$("$cockpit/bin/orchestrator-brief") || return
  tab=$(herdr-app ls 2>/dev/null | jq -r --arg a "$HC_TERMINAL_ID" \
    '.spaces[].tabs[] | select(any(.terminals[]; .terminal == $a)) | "\(.id) \(.name)"')
  if [[ -z $tab ]]; then
    echo "claudeorch: tab not found, so it keeps its name; /clear will not re-brief" >&2
  elif [[ ${tab#* } != (orchestrator|coordinator) ]]; then
    herdr-app do tab.rename --id "${tab%% *}" --name orchestrator >/dev/null ||
      echo "claudeorch: could not rename the tab" >&2
  fi
  # "fable" and "opus" are the CLI's aliases for the newest model of each family, so no version is pinned here.
  cd "$cockpit" && claude --model "$model" --effort xhigh "$brief"
}

# Kubernetes shortcuts
alias k='kubectl'
alias kgp='kubectl get pods -o wide'
alias kgs='kubectl get services -o wide'
alias kgd='kubectl get deployments -o wide'
alias kgn='kubectl get nodes -o wide'
alias kdesc='kubectl describe'
alias klogs='kubectl logs'
alias kexec='kubectl exec -it'
alias kctx='kubectl config current-context'
alias kns='kubectl config view --minify --output "jsonpath={..namespace}"'
