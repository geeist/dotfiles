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

# git_file_config FILE ARGS...: git config on FILE only. The system and global git
# files stay out: an error in ~/.gitconfig must not make a read of FILE fail, or
# give an empty list of package groups.
git_file_config() {
  local file="$1"
  shift
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git config -f "$file" "$@"
}

# machine_get KEY [DEFAULT]: the last value of KEY, or DEFAULT.
machine_get() {
  git_file_config "$MACHINE_CONF" --get "$1" 2>/dev/null || printf '%s\n' "${2-}"
}

# machine_get_path KEY [DEFAULT]: like machine_get, with a leading ~ expanded.
machine_get_path() {
  git_file_config "$MACHINE_CONF" --type=path --get "$1" 2>/dev/null || printf '%s\n' "${2-}"
}

# machine_get_bool KEY DEFAULT: prints true or false. An invalid value also gives
# DEFAULT: machine_bool_problem reports it.
machine_get_bool() {
  git_file_config "$MACHINE_CONF" --type=bool --get "$1" 2>/dev/null || printf '%s\n' "$2"
}

# machine_bool_problem KEY: one line when KEY is set, but is not true or false.
machine_bool_problem() {
  git_file_config "$MACHINE_CONF" --get "$1" >/dev/null 2>&1 || return 0
  git_file_config "$MACHINE_CONF" --type=bool --get "$1" >/dev/null 2>&1 && return 0
  echo "$1 is not true or false"
}

# machine_get_all KEY: all values of KEY, one per line, in file order.
machine_get_all() {
  git_file_config "$MACHINE_CONF" --get-all "$1" 2>/dev/null || true
}

# machine_groups: the extra package groups of this Mac, one per line.
machine_groups() {
  machine_get_all packages.group
}

# machine_identities: the identity labels, one per line, in file order.
machine_identities() {
  git_file_config "$MACHINE_CONF" --name-only --list 2>/dev/null \
    | sed -n 's/^identity\.\(.*\)\.[^.]*$/\1/p' \
    | awk '!seen[$0]++'
}

# machine_group_problems: one line for each package group of the machine file
# that has an invalid name or no Brewfile. The lines never show an invalid name:
# people paste the output of recon.
machine_group_problems() {
  local group
  while IFS= read -r group; do
    [ -n "$group" ] || continue
    case "$group" in
      *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-]*)
        echo "a package group name has a character other than a letter, a digit, _ or -"
        continue
        ;;
    esac
    [ -f "$(group_brewfile "$group")" ] || echo "package group \"$group\" has no homebrew/$group.Brewfile"
  done <<EOF
$(machine_groups)
EOF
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
# stderr and is skipped: so install.sh and recon check the groups first
# (machine_group_problems), and --cleanup never runs with a group left out.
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

# brew_cleanup_list: reads the output of `brew bundle cleanup` (without --force)
# from stdin. Prints one "KIND NAME" line for each package or tap that it would
# remove. KIND is formula, cask, tap, or another kind in lowercase.
brew_cleanup_list() {
  local line kind="" word
  while IFS= read -r line; do
    case "$line" in
      "Would uninstall casks:") kind=cask; continue ;;
      "Would uninstall formulae:") kind=formula; continue ;;
      "Would untap:") kind=tap; continue ;;
      "Would uninstall "*":")
        kind="${line#Would uninstall }"
        kind="$(printf '%s' "${kind%:}" | tr '[:upper:]' '[:lower:]')"
        continue
        ;;
      Would* | Run* | "==>"* | Warning:* | Error:* | "") kind=""; continue ;;
    esac
    [ -n "$kind" ] || continue
    # On a terminal, brew prints the names in columns: split the line into words.
    set -f
    for word in $line; do printf '%s %s\n' "$kind" "$word"; done
    set +f
  done
}

# --- Generated git files ------------------------------------------------------
# install.sh writes three kinds of files from the identity keys of the machine file:
# ~/.config/git/identity (the default identity, signing, one includeIf rule for each
# folder), ~/.config/git/identity.<label> (one for each other identity) and
# ~/.config/git/allowed_signers. Each render_* function prints the text of one file
# to stdout and writes no file, so recon can compare the text with the file.

GIT_XDG_DIR="$HOME/.config/git"
GENERATED_LINE='# Generated by install.sh from ~/.config/dotfiles/machine.conf. Do not edit.'
DEFAULT_SIGNING_KEY='~/.ssh/id_ed25519.pub'

# expand_tilde PATH: PATH with a leading ~ replaced by $HOME.
expand_tilde() {
  case "$1" in
    "~") printf '%s\n' "$HOME" ;;
    "~/"*) printf '%s/%s\n' "$HOME" "${1#"~/"}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# key_path_problem PATH: one line when PATH is not a good path for a key. It must
# start with ~/ or /, and it must be outside this repo, which can be public.
key_path_problem() {
  case "$1" in
    "~/"* | /*) ;;
    *) echo "give a path that starts with ~/ or /"; return 0 ;;
  esac
  case "$(expand_tilde "$1")/" in
    "$DOTFILES_DIR"/*) echo "the key is in the dotfiles repo: keep keys outside the repo" ;;
  esac
}

# shell_quote TEXT: TEXT in single quotes, as one word for sh.
shell_quote() {
  printf "'%s'\n" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

# git_escape TEXT: TEXT with a backslash before each \ and ".
git_escape() {
  local v=${1//\\/\\\\}
  v=${v//\"/\\\"}
  printf '%s\n' "$v"
}

# git_value VALUE: VALUE as a git config value. A value with " \ # ; or with a space
# at its start or end gets double quotes.
git_value() {
  case "$1" in
    *[\"\\#\;]* | [[:space:]]* | *[[:space:]]) printf '"%s"\n' "$(git_escape "$1")" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# git_default_label: the label of the default identity.
git_default_label() {
  machine_get git.default default
}

# git_label_ok LABEL: returns 0 when LABEL has only lowercase letters, digits and -.
git_label_ok() {
  case "$1" in "" | *[!abcdefghijklmnopqrstuvwxyz0123456789-]*) return 1 ;; esac
}

# git_signing_key LABEL: the signing key of LABEL as the machine file writes it
# (with ~): its own signingKey, else the key of the default identity, else
# ~/.ssh/id_ed25519.pub.
git_signing_key() {
  local key
  key="$(machine_get "identity.$1.signingKey")"
  [ -n "$key" ] || key="$(machine_get "identity.$(git_default_label).signingKey" "$DEFAULT_SIGNING_KEY")"
  printf '%s\n' "$key"
}

# git_ssh_key LABEL: the private key for push of LABEL: its own sshKey, else the
# sshKey of the default identity, else nothing (the normal SSH setup).
git_ssh_key() {
  local key
  key="$(machine_get "identity.$1.sshKey")"
  [ -n "$key" ] || key="$(machine_get "identity.$(git_default_label).sshKey")"
  printf '%s\n' "$key"
}

# git_any_ssh_key: returns 0 when an identity of the machine file has an sshKey.
git_any_ssh_key() {
  git_file_config "$MACHINE_CONF" --get-regexp '^identity\..*\.sshkey$' >/dev/null 2>&1
}

# git_ssh_command KEY: the core.sshCommand value for the private key KEY.
git_ssh_command() {
  printf 'ssh -i %s -o IdentitiesOnly=yes\n' "$(shell_quote "$(expand_tilde "$1")")"
}

# git_identity_problems: one line for each problem of the git keys in the machine
# file. No output: the generated files can be written. The lines name keys and
# valid labels, never a value: people paste the output of recon.
git_identity_problems() {
  local def labels label kind key problem
  def="$(git_default_label)"
  labels="$(machine_identities)"
  if ! git_label_ok "$def"; then
    echo "git.default is not a valid label: use lowercase letters, digits and - only"
  else
    case "
$labels
" in
      *"
$def
"*) ;;
      *) echo "git.default is \"$def\", but the file has no [identity \"$def\"] section" ;;
    esac
    [ -n "$(machine_get "identity.$def.name")" ] || echo "identity.$def.name is missing: the default identity needs a name"
  fi
  machine_bool_problem git.sign
  while IFS= read -r label; do
    [ -n "$label" ] || continue
    if ! git_label_ok "$label"; then
      echo "an identity label has a character other than lowercase letters, digits and -"
      continue
    fi
    [ -n "$(machine_get "identity.$label.email")" ] || echo "identity.$label.email is missing"
    if [ "$label" != "$def" ] && [ -z "$(machine_get_all "identity.$label.folder")" ]; then
      echo "identity.$label.folder is missing: an identity that is not the default needs a folder"
    fi
    for kind in signingKey sshKey; do
      key="$(machine_get "identity.$label.$kind")"
      [ -n "$key" ] || continue
      problem="$(key_path_problem "$key")"
      [ -z "$problem" ] || echo "identity.$label.$kind: $problem"
    done
  done <<LABELS
$labels
LABELS
}

# render_git_identity: the text of ~/.config/git/identity.
render_git_identity() {
  local def name email ssh label folder
  def="$(git_default_label)"
  name="$(machine_get "identity.$def.name")"
  email="$(machine_get "identity.$def.email")"
  echo "$GENERATED_LINE"
  echo "[user]"
  [ -z "$name" ] || printf '\tname = %s\n' "$(git_value "$name")"
  [ -z "$email" ] || printf '\temail = %s\n' "$(git_value "$email")"
  if [ "$(machine_get_bool git.sign true)" = true ]; then
    printf '\tsigningkey = %s\n' "$(git_value "$(git_signing_key "$def")")"
    printf '%s\n' "" "[commit]" "	gpgsign = true" "[tag]" "	gpgsign = true" "[gpg]" "	format = ssh" \
      '[gpg "ssh"]' "	allowedSignersFile = ~/.config/git/allowed_signers"
  fi
  ssh="$(machine_get "identity.$def.sshKey")"
  [ -z "$ssh" ] || printf '\n[core]\n\tsshCommand = %s\n' "$(git_value "$(git_ssh_command "$ssh")")"
  # The rules come after [user] and [core], so they win in their folders.
  while IFS= read -r label; do
    [ -n "$label" ] && [ "$label" != "$def" ] || continue
    while IFS= read -r folder; do
      [ -n "$folder" ] || continue
      case "$folder" in */) ;; *) folder="$folder/" ;; esac
      printf '\n[includeIf "gitdir:%s"]\n\tpath = ~/.config/git/identity.%s\n' "$(git_escape "$folder")" "$label"
    done <<FOLDERS
$(machine_get_all "identity.$label.folder")
FOLDERS
  done <<LABELS
$(machine_identities)
LABELS
}

# render_git_identity_label LABEL: the text of ~/.config/git/identity.LABEL, for an
# identity that is not the default. It has all the keys of LABEL: its own values,
# else those of the default identity. So when a folder of LABEL is in a folder of
# another identity, LABEL takes no value from that identity.
render_git_identity_label() {
  local label="$1" def name email ssh
  def="$(git_default_label)"
  name="$(machine_get "identity.$label.name")"
  [ -n "$name" ] || name="$(machine_get "identity.$def.name")"
  email="$(machine_get "identity.$label.email")"
  ssh="$(git_ssh_key "$label")"
  echo "$GENERATED_LINE"
  echo "[user]"
  [ -z "$name" ] || printf '\tname = %s\n' "$(git_value "$name")"
  [ -z "$email" ] || printf '\temail = %s\n' "$(git_value "$email")"
  if [ "$(machine_get_bool git.sign true)" = true ]; then
    printf '\tsigningkey = %s\n' "$(git_value "$(git_signing_key "$label")")"
  fi
  if [ -n "$ssh" ]; then
    printf '\n[core]\n\tsshCommand = %s\n' "$(git_value "$(git_ssh_command "$ssh")")"
  elif git_any_ssh_key; then
    # The normal SSH setup, also inside a folder of an identity with an sshKey.
    printf '\n[core]\n\tsshCommand = ssh\n'
  fi
}

# render_allowed_signers: the text of ~/.config/git/allowed_signers, one line for
# each identity: "<email> <type> <key>" from its signing key. A missing key file
# gives a warning on stderr and no line.
render_allowed_signers() {
  local label email pub
  echo "$GENERATED_LINE"
  while IFS= read -r label; do
    [ -n "$label" ] || continue
    email="$(machine_get "identity.$label.email")"
    pub="$(expand_tilde "$(git_signing_key "$label")")"
    pub="${pub%.pub}.pub"
    if [ -f "$pub" ]; then
      printf '%s %s\n' "$email" "$(awk 'NR == 1 { print $1, $2 }' "$pub")"
    else
      print_warning "Signing key $(tilde_path "$pub") of identity \"$label\" is missing: no allowed_signers line" >&2
    fi
  done <<LABELS
$(machine_identities)
LABELS
}
