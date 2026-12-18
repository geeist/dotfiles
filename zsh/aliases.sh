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

# Kiri engine lifecycle (kiri engine restart applies new CPU and memory values)
alias kistart='kiri engine start'
alias kistop='kiri engine stop'
alias kistat='kiri engine status'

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
