# lib/common.sh: shared helpers for install.sh and recon.
#
# Source this file. It only sets variables and defines functions: it changes no
# file and runs no command when you source it. It runs with /bin/bash 3.2 under
# `set -euo pipefail`, so it uses no bash 4 features.

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BREWFILE_DIR="$DOTFILES_DIR/homebrew"
BREWFILE_LOCAL="$HOME/.config/homebrew/Brewfile.local"
MACHINE_CONF="$HOME/.config/dotfiles/machine.conf"
MACHINE_EXAMPLE="$DOTFILES_DIR/local/machine.conf.example"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# tilde_path PATH: PATH with a leading $HOME shown as ~.
tilde_path() {
  case "$1" in
    "$HOME"/*) printf '~/%s\n' "${1#"$HOME"/}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# --- Machine file -------------------------------------------------------------
# ~/.config/dotfiles/machine.conf holds the facts of this Mac (package groups, git
# identities). It is in git-config format; local/machine.conf.example shows all keys.
# A missing file or a missing key gives the default (or nothing).

# machine_get KEY [DEFAULT]: the last value of KEY, or DEFAULT.
machine_get() {
  git config -f "$MACHINE_CONF" --get "$1" 2>/dev/null || printf '%s\n' "${2-}"
}

# machine_get_path KEY [DEFAULT]: like machine_get, with a leading ~ expanded.
machine_get_path() {
  git config -f "$MACHINE_CONF" --type=path --get "$1" 2>/dev/null || printf '%s\n' "${2-}"
}

# machine_get_bool KEY DEFAULT: prints true or false.
machine_get_bool() {
  git config -f "$MACHINE_CONF" --type=bool --get "$1" 2>/dev/null || printf '%s\n' "$2"
}

# machine_get_all KEY: all values of KEY, one per line, in file order.
machine_get_all() {
  git config -f "$MACHINE_CONF" --get-all "$1" 2>/dev/null || true
}

# machine_groups: the extra package groups of this Mac, one per line.
machine_groups() {
  machine_get_all packages.group
}

# machine_identities: the identity labels, one per line, in file order.
machine_identities() {
  git config -f "$MACHINE_CONF" --name-only --list 2>/dev/null \
    | sed -n 's/^identity\.\(.*\)\.[^.]*$/\1/p' \
    | awk '!seen[$0]++'
}

# --- Package groups -----------------------------------------------------------
# Each homebrew/<group>.Brewfile is one group. Line 1 of the file is a short
# comment that describes it. core is on every Mac; the machine file selects the rest.

# group_brewfile GROUP: the path of the Brewfile of GROUP.
group_brewfile() {
  printf '%s\n' "$BREWFILE_DIR/$1.Brewfile"
}

# available_groups: all group names, one per line, core first.
available_groups() {
  local f name
  [ -f "$(group_brewfile core)" ] && echo core
  for f in "$BREWFILE_DIR"/*.Brewfile; do
    [ -f "$f" ] || continue
    name="$(basename "$f" .Brewfile)"
    [ "$name" = core ] || echo "$name"
  done
}

# group_summary GROUP: line 1 of the Brewfile of GROUP, without the leading "# ".
group_summary() {
  sed -n '1s/^#[[:space:]]*//p' "$(group_brewfile "$1")"
}

# brewfiles: prints the core Brewfile, the Brewfiles of the groups in the machine
# file, then ~/.config/homebrew/Brewfile.local (if it exists). `brew bundle` reads
# this text from stdin (--file=-). A group without a Brewfile gives a warning on
# stderr and is skipped.
brewfiles() {
  local group done_groups=" core "
  cat "$(group_brewfile core)"
  while IFS= read -r group; do
    [ -n "$group" ] || continue
    case "$done_groups" in *" $group "*) continue ;; esac
    done_groups="$done_groups$group "
    if [ -f "$(group_brewfile "$group")" ]; then
      echo
      cat "$(group_brewfile "$group")"
    else
      print_warning "Package group '$group' has no file homebrew/$group.Brewfile; skipped" >&2
    fi
  done <<EOF
$(machine_groups)
EOF
  if [ -f "$BREWFILE_LOCAL" ]; then
    echo
    cat "$BREWFILE_LOCAL"
  fi
}
