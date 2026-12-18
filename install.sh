#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

# 1 with --cleanup (main sets it). A shell that sources this file keeps 0.
CLEANUP=0

preflight() {
  if [[ "$OSTYPE" != darwin* ]]; then
    print_error "This installer is macOS-only (detected: $OSTYPE)."
    exit 1
  fi
  if ! git --version >/dev/null 2>&1; then
    print_error "git not found. Install the Xcode Command Line Tools: xcode-select --install"
    exit 1
  fi
}

# Homebrew is necessary from here on. The machine questions run before, because
# they need git only.
require_brew() {
  command -v brew >/dev/null 2>&1 && return 0
  print_error "Homebrew not found. Install it with this command (from https://brew.sh):"
  echo '  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
  print_error "Do its \"Next steps\" to put brew on your PATH, then run ./install.sh again."
  exit 1
}

backup_file() {
  local target="$1"
  if [ -e "$target" ] || [ -L "$target" ]; then
    local backup="${target}.bak.$(date +%s)"
    cp -RP "$target" "$backup"
    print_warning "Backed up $target → $backup"
  fi
}

# link_file SRC DST: makes DST a link to SRC. It stops when SRC is missing, so a
# step whose repo file was removed never makes a broken link.
link_file() {
  local src="$1" dst="$2"
  if [ ! -e "$src" ]; then
    print_error "$src is missing: $dst not linked. Restore the file, or remove its install step."
    return 1
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    print_status "$(basename "$dst") already linked"
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    backup_file "$dst"
    rm -rf "$dst"
  fi
  ln -s "$src" "$dst"
  print_success "Linked $dst → $src"
}

# copy_if_missing SRC DST: copies the template SRC to DST when DST is missing. A
# file at DST (also a link to a file) stays as it is. A link to a missing file is
# backed up, then replaced. Something else at DST (a folder) gets a warning.
copy_if_missing() {
  local src="$1" dst="$2"
  if [ -f "$dst" ]; then
    print_status "$dst already exists"
    return
  elif [ -L "$dst" ] && [ ! -e "$dst" ]; then
    print_warning "$dst is a link to a missing file: replacing it with the template"
    backup_file "$dst"
    rm -f "$dst"
  elif [ -e "$dst" ]; then
    print_warning "$dst exists, but is not a file. Move it away, then run ./install.sh again."
    return
  fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  print_success "Created $dst from local/$(basename "$src")"
}

# --- Machine file questions -----------------------------------------------------
# machine_setup writes ~/.config/dotfiles/machine.conf (see lib/common.sh) from
# answers on the terminal. It runs when the file is missing, or with --setup.

MACHINE_TMP=""

# ask VAR PROMPT [DEFAULT [SHOWN]]: reads one answer from stdin into VAR. Enter
# gives DEFAULT. The prompt shows SHOWN (or DEFAULT) in brackets.
ask() {
  local __ask_prompt="$2" __ask_shown="${4-${3-}}" __ask_answer
  [ -z "$__ask_shown" ] || __ask_prompt="$__ask_prompt [$__ask_shown]"
  if ! read -r -p "$__ask_prompt: " __ask_answer; then
    echo
    print_error "No answer (end of input): install.sh stopped."
    exit 1
  fi
  [ -n "$__ask_answer" ] || __ask_answer="${3-}"
  printf -v "$1" '%s' "$__ask_answer"
}

# ask_yes_no PROMPT DEFAULT: DEFAULT is y or n. Returns 0 for yes.
ask_yes_no() {
  local __yn_answer __yn_shown="y/N"
  [ "$2" != y ] || __yn_shown="Y/n"
  while :; do
    ask __yn_answer "$1" "$2" "$__yn_shown"
    case "$__yn_answer" in
      [Yy] | [Yy][Ee][Ss]) return 0 ;;
      [Nn] | [Nn][Oo]) return 1 ;;
      *) print_warning "Answer y or n." ;;
    esac
  done
}

# ask_email VAR PROMPT [DEFAULT]
ask_email() {
  while :; do
    ask "$1" "$2" "${3-}"
    case "${!1}" in
      ?*@?*) return 0 ;;
      *) print_warning "Give an e-mail address." ;;
    esac
  done
}

# ask_key VAR PROMPT DEFAULT [SHOWN [NONE]]: like ask, for the path of a key. It
# asks again until key_path_problem accepts the path. The answer NONE gives "".
ask_key() {
  local __key_answer __key_problem
  while :; do
    ask __key_answer "$2" "$3" "${4-$3}"
    if [ -n "${5-}" ] && [ "$__key_answer" = "$5" ]; then __key_answer=""; fi
    [ -n "$__key_answer" ] || break
    __key_problem="$(key_path_problem "$__key_answer")"
    [ -n "$__key_problem" ] || break
    print_warning "$__key_problem"
  done
  printf -v "$1" '%s' "$__key_answer"
}

# machine_add KEY VALUE: adds one line to the new machine file.
machine_add() {
  git_file_config "$MACHINE_TMP" --add "$1" "$2"
}

# machine_ask_groups DEFAULT: shows the groups and adds the answer to the new file.
machine_ask_groups() {
  local group answer word chosen valid all
  all=" $(available_groups | tr '\n' ' ')"
  echo "Package groups (homebrew/<group>.Brewfile):"
  while IFS= read -r group; do
    printf '  %-6s %s\n' "$group" "$(group_summary "$group")"
  done <<EOF
$(available_groups)
EOF
  while :; do
    ask answer "Extra package groups (core is always installed)" "$1"
    chosen=" " valid=1
    set -f
    for word in $answer; do
      case "$word" in
        core | none) ;;
        *)
          case "$all" in
            *" $word "*) case "$chosen" in *" $word "*) ;; *) chosen="$chosen$word " ;; esac ;;
            *) print_warning "Unknown group: $word"; valid=0 ;;
          esac
          ;;
      esac
    done
    set +f
    [ "$valid" -eq 0 ] || break
    print_warning "Give group names from the list, or none."
  done
  set -f
  for word in $chosen; do machine_add packages.group "$word"; done
  set +f
}

# machine_ask_folders VAR LABEL: asks for the folders of LABEL, one folder for each
# question, so a folder name can have spaces. The current folders are the
# defaults. Sets VAR to the folders, one per line. It asks until VAR has a folder.
machine_ask_folders() {
  local __f_list="" __f_answer __f_folder __f_prompt
  while IFS= read -r __f_folder <&4; do
    [ -n "$__f_folder" ] || continue
    ask __f_answer "Folder for \"$2\" (none: remove it)" "$__f_folder"
    [ "$__f_answer" = none ] || __f_list="$__f_list$__f_answer
"
  done 4<<EOF
$(machine_get_all "identity.$2.folder")
EOF
  while :; do
    __f_prompt="Folder for \"$2\""
    [ -z "$__f_list" ] || __f_prompt="Another folder for \"$2\" (Enter: no more)"
    ask __f_answer "$__f_prompt"
    if [ -n "$__f_answer" ]; then
      __f_list="$__f_list$__f_answer
"
    elif [ -n "$__f_list" ]; then
      break
    else
      print_warning "Give one folder or more."
    fi
  done
  printf -v "$1" '%s' "$__f_list"
}

# machine_ask_identity LABEL SIGN: asks the keys of one folder identity and adds
# them to the new file. The values in the current file are the defaults.
machine_ask_identity() {
  local label="$1" sign="$2" name email folders key ssh current folder
  name="$(machine_get "identity.$label.name")"
  ask_email email "E-mail for \"$label\"" "$(machine_get "identity.$label.email")"
  machine_ask_folders folders "$label"
  key="$(machine_get "identity.$label.signingKey")"
  if [ "$sign" = true ]; then
    current="$key"
    ask_key key "Signing key for \"$label\" (default: the key of the default identity)" \
      "$current" "${current:-default}" default
  fi
  current="$(machine_get "identity.$label.sshKey")"
  ask_key ssh "SSH key for push for \"$label\" (none: the SSH key of the default identity)" \
    "$current" "${current:-none}" none

  [ -z "$name" ] || machine_add "identity.$label.name" "$name"
  machine_add "identity.$label.email" "$email"
  [ -z "$key" ] || machine_add "identity.$label.signingKey" "$key"
  [ -z "$ssh" ] || machine_add "identity.$label.sshKey" "$ssh"
  while IFS= read -r folder; do
    [ -n "$folder" ] || continue
    case "$folder" in */) ;; *) folder="$folder/" ;; esac
    machine_add "identity.$label.folder" "$folder"
  done <<EOF
$folders
EOF
}

# machine_keep_other_keys: copies the keys that have no question (for example
# kiri.cpu) from the current machine file into the new file.
machine_keep_other_keys() {
  [ -f "$MACHINE_CONF" ] || return 0
  local entry key value
  while IFS= read -r -d '' entry; do
    key="${entry%%$'\n'*}"
    if [ "$key" = "$entry" ]; then value=true; else value="${entry#*$'\n'}"; fi
    case "$key" in packages.* | git.* | identity.* | macos.defaults) continue ;; esac
    machine_add "$key" "$value"
  done < <(git_file_config "$MACHINE_CONF" -z --list 2>/dev/null || true)
}

machine_setup() {
  local setup="$1" groups label name_answer email_answer sign key ssh current other new_label labels macos

  if [ -f "$MACHINE_CONF" ] && ! git_file_config "$MACHINE_CONF" --list >/dev/null 2>&1; then
    print_error "$(tilde_path "$MACHINE_CONF") has a syntax error:"
    git_file_config "$MACHINE_CONF" --list 2>&1 >/dev/null | sed 's/^/  /' || true
    [ "$setup" -eq 1 ] || { print_error "Correct the file, or run ./install.sh --setup."; exit 1; }
  fi
  if [ -f "$MACHINE_CONF" ] && [ "$setup" -eq 0 ]; then
    print_status "Machine file: $(tilde_path "$MACHINE_CONF")"
    return 0
  fi
  if [ ! -t 0 ]; then
    if [ -f "$MACHINE_CONF" ]; then
      print_error "--setup asks questions, so it needs a terminal."
    else
      print_error "No machine file $(tilde_path "$MACHINE_CONF"), and no terminal for the setup questions."
      print_error "Copy $(tilde_path "$MACHINE_EXAMPLE") to $(tilde_path "$MACHINE_CONF"), edit it, then run ./install.sh again."
    fi
    exit 1
  fi

  if [ -f "$MACHINE_CONF" ]; then
    print_status "Setup of $(tilde_path "$MACHINE_CONF"). The current values are in brackets: Enter keeps them."
  else
    print_status "No machine file yet. Answer the questions to write $(tilde_path "$MACHINE_CONF")."
  fi
  MACHINE_TMP="$(mktemp "${TMPDIR:-/tmp}/machine.conf.XXXXXX")"
  trap 'rm -f "$MACHINE_TMP"' EXIT
  printf '%s\n' \
    "# ~/.config/dotfiles/machine.conf: this Mac only. Not in the repo." \
    "# Written by install.sh. Edit it, then run ./install.sh. Or run ./install.sh --setup." \
    "# All keys: local/machine.conf.example in the dotfiles repo." >"$MACHINE_TMP"

  # 1. Package groups
  if [ -f "$MACHINE_CONF" ]; then
    groups="$(machine_groups | tr '\n' ' ')"
  else
    groups="$(available_groups | grep -vx core | tr '\n' ' ' || true)"
  fi
  groups="${groups% }"
  machine_ask_groups "${groups:-none}"

  # 2. to 4. The default identity: name, e-mail, signing
  label="$(machine_get git.default default)"
  ask name_answer "Your name" "$(machine_get "identity.$label.name")"
  while [ -z "$name_answer" ]; do ask name_answer "Your name"; done
  ask_email email_answer "Default e-mail (for all folders without an identity of their own)" \
    "$(machine_get "identity.$label.email")"
  sign=false
  if ask_yes_no "Sign commits with SSH?" "$([ "$(machine_get_bool git.sign true)" = true ] && echo y || echo n)"; then
    sign=true
  fi
  key="$(machine_get "identity.$label.signingKey")"
  if [ "$sign" = true ]; then
    ask_key key "Signing key" "${key:-$DEFAULT_SIGNING_KEY}"
  fi
  current="$(machine_get "identity.$label.sshKey")"
  ask_key ssh "SSH key for push (none: the normal SSH setup)" "$current" "${current:-none}" none
  machine_add git.default "$label"
  machine_add git.sign "$sign"
  machine_add "identity.$label.name" "$name_answer"
  machine_add "identity.$label.email" "$email_answer"
  [ -z "$key" ] || machine_add "identity.$label.signingKey" "$key"
  [ -z "$ssh" ] || machine_add "identity.$label.sshKey" "$ssh"
  labels=" $label "

  # 5. Folder identities: the current ones first, then new ones
  while IFS= read -r other <&3; do
    [ -n "$other" ] && [ "$other" != "$label" ] || continue
    if ! git_label_ok "$other"; then
      print_warning "An identity label has a character other than lowercase letters, digits and -: not kept."
      continue
    fi
    if ask_yes_no "Keep the identity \"$other\" ($(machine_get "identity.$other.email"))?" y; then
      machine_ask_identity "$other" "$sign"
      labels="$labels$other "
    fi
  done 3<<EOF
$(machine_identities)
EOF
  while ask_yes_no "Add an identity for some folders?" n; do
    while :; do
      ask new_label "Label (lowercase letters, digits and -)"
      if ! git_label_ok "$new_label"; then
        print_warning "Use lowercase letters, digits and - only."
        continue
      fi
      case "$labels" in *" $new_label "*) print_warning "\"$new_label\" exists already." ;; *) break ;; esac
    done
    machine_ask_identity "$new_label" "$sign"
    labels="$labels$new_label "
  done

  # 6. macOS settings
  macos=false
  if ask_yes_no "Apply the macOS settings of macos/defaults.sh (Finder, Dock, keyboard, trackpad)?" \
    "$([ "$(machine_get_bool macos.defaults false)" = true ] && echo y || echo n)"; then
    macos=true
  fi
  machine_add macos.defaults "$macos"
  machine_keep_other_keys

  # 7. Show the file, then write it
  echo
  sed 's/^/  /' "$MACHINE_TMP"
  echo
  if ! ask_yes_no "Write $(tilde_path "$MACHINE_CONF")?" y; then
    print_warning "Not written. Nothing was installed."
    exit 1
  fi
  mkdir -p "$(dirname "$MACHINE_CONF")"
  [ ! -f "$MACHINE_CONF" ] || backup_file "$MACHINE_CONF"
  mv "$MACHINE_TMP" "$MACHINE_CONF"
  trap - EXIT
  print_success "Wrote $(tilde_path "$MACHINE_CONF")"
}

# machine_check: stops when the machine file has a problem, before Homebrew runs.
# A package group without a Brewfile also stops it: else --cleanup would remove
# the packages of that group.
machine_check() {
  local problems line
  problems="$(git_identity_problems; machine_group_problems; machine_bool_problem macos.defaults)"
  [ -n "$problems" ] || return 0
  while IFS= read -r line; do print_error "$line"; done <<PROBLEMS
$problems
PROBLEMS
  print_error "Correct $(tilde_path "$MACHINE_CONF") (or run ./install.sh --setup), then run ./install.sh again."
  exit 1
}

# The local layer: one untracked file per tool, outside the repo, for items that
# are machine-specific, private or experimental. The repo configs load them, or
# the tool reads them natively. Existing files are never changed.
install_local_files() {
  print_status "Creating missing local files..."
  copy_if_missing "$SCRIPT_DIR/local/zshrc.local.example"    "$HOME/.zshrc.local"
  copy_if_missing "$SCRIPT_DIR/local/gitconfig.example"      "$HOME/.gitconfig"
  copy_if_missing "$SCRIPT_DIR/local/rex.local.lua.example"  "$HOME/.config/rex/local.lua"
  copy_if_missing "$SCRIPT_DIR/local/Brewfile.local.example" "$BREWFILE_LOCAL"
}

# recon compares the Mac with the repo and the machine file, and changes nothing.
# Its differences are a report, not an install error: install.sh still returns 0.
# recon also reports the Brewfile drift and tracked files with uncommitted changes.
run_recon() {
  print_status "Comparing this Mac with the repo (./recon)..."
  local rc=0
  "$SCRIPT_DIR/recon" || rc=$?
  case "$rc" in
    0) ;;
    1) print_warning "recon found differences: see the lines above. Run ./recon again after a fix." ;;
    *) print_warning "recon stopped with exit $rc." ;;
  esac
  return 0
}

install_zsh_config() {
  print_status "Installing zsh configuration..."
  link_file "$SCRIPT_DIR/zsh/.zshrc" "$HOME/.zshrc"
}

install_aliases() {
  print_status "Installing zsh aliases..."
  link_file "$SCRIPT_DIR/zsh/aliases.sh" "$HOME/.config/zsh/aliases.sh"
}

# Only init.lua: ~/.config/rex also holds files that Rex writes itself (for
# example by `rex terminfo setup`). Rex keeps its theme and font in its settings.
install_rex_config() {
  print_status "Installing Rex configuration..."
  link_file "$SCRIPT_DIR/rex/init.lua" "$HOME/.config/rex/init.lua"
}

# Zed has no include file, so the whole settings file is shared. Zed reads
# ~/.config/zed/settings.json; its prompts/ folder is a database and stays out.
install_zed_config() {
  print_status "Installing Zed configuration..."
  link_file "$SCRIPT_DIR/zed/settings.json" "$HOME/.config/zed/settings.json"
}

# Only the keys that are different from the Atuin defaults. The history, key and
# session files are in ~/.local/share/atuin and never go into the repo.
install_atuin_config() {
  print_status "Installing Atuin configuration..."
  link_file "$SCRIPT_DIR/atuin/config.toml" "$HOME/.config/atuin/config.toml"
}

install_starship_config() {
  print_status "Installing Starship configuration..."
  link_file "$SCRIPT_DIR/starship/starship.toml" "$HOME/.config/starship.toml"
}

# Only config.json, with the settings that are different from the Ardia
# defaults: ~/.config/ardia also holds files that Ardia writes itself (the CLI
# in plugins/, the schemas). Ardia reads the file and never writes it.
install_ardia_config() {
  print_status "Installing Ardia configuration..."
  link_file "$SCRIPT_DIR/ardia/config.json" "$HOME/.config/ardia/config.json"
}

# The macOS settings of macos/defaults.sh, only with macos.defaults = true.
install_macos_defaults() {
  if [ "$(machine_get_bool macos.defaults false)" != true ]; then
    print_status "macOS settings: off (macos.defaults in the machine file)"
    return 0
  fi
  print_status "Applying the macOS settings of macos/defaults.sh..."
  "$SCRIPT_DIR/macos/defaults.sh"
}

install_git_config() {
  print_status "Installing git configuration..."
  link_file "$SCRIPT_DIR/git/config" "$HOME/.config/git/config"
  link_file "$SCRIPT_DIR/git/ignore" "$HOME/.config/git/ignore"
}

# write_generated FILE COMMAND...: writes the output of COMMAND to FILE, but only
# when the text changed. Prints one status line. It never writes through a link,
# and it backs up a file that it did not generate. The new file comes from a
# temporary file in the same folder (one rename), so it is never half written.
write_generated() {
  local file="$1" dir tmp old=""
  shift
  dir="$(dirname "$file")"
  if [ -d "$file" ] && [ ! -L "$file" ]; then
    print_error "$(tilde_path "$file") is a folder: move it away, then run ./install.sh again."
    return 1
  fi
  mkdir -p "$dir"
  tmp="$(mktemp "$dir/.dotfiles-generated.XXXXXX")"
  if ! "$@" >"$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  if [ ! -L "$file" ] && [ -f "$file" ] && cmp -s "$tmp" "$file"; then
    rm -f "$tmp"
    print_status "$(tilde_path "$file") unchanged"
    return 0
  fi
  if [ -L "$file" ]; then
    old=link
    backup_file "$file"
    rm -f "$file"
  elif [ -f "$file" ]; then
    old="$(head -n 1 "$file")"
    [ "$old" = "$GENERATED_LINE" ] || backup_file "$file"
  fi
  mv -f "$tmp" "$file"
  if [ -z "$old" ]; then
    print_success "Wrote $(tilde_path "$file")"
  elif [ "$old" = "$GENERATED_LINE" ]; then
    print_success "Updated $(tilde_path "$file")"
  else
    print_warning "Replaced $(tilde_path "$file"): install.sh did not generate the old file (see the backup)"
  fi
}

# install_git_identities writes the generated git files (see lib/common.sh) from the
# identity keys of the machine file. First it runs ssh-keygen for each signing key
# and SSH key that is missing. The file of an identity that left the machine file
# stays: recon reports it.
install_git_identities() {
  print_status "Writing the git identity files from $(tilde_path "$MACHINE_CONF")..."
  local problems line sign def label email signing ssh key seen="" new_keys=""
  problems="$(git_identity_problems)"
  if [ -n "$problems" ]; then
    while IFS= read -r line; do print_error "$line"; done <<PROBLEMS
$problems
PROBLEMS
    print_error "Correct $(tilde_path "$MACHINE_CONF") (or run ./install.sh --setup), then run ./install.sh again."
    exit 1
  fi
  sign="$(machine_get_bool git.sign true)"
  def="$(git_default_label)"

  # 1. Keys. The loop reads fd 3, so ssh-keygen can read the passphrase from stdin.
  while IFS= read -r label <&3; do
    [ -n "$label" ] || continue
    email="$(machine_get "identity.$label.email")"
    signing=""
    [ "$sign" != true ] || signing="$(git_signing_key "$label")"
    ssh="$(machine_get "identity.$label.sshKey")"
    for key in "$signing" "$ssh"; do
      [ -n "$key" ] || continue
      key="$(expand_tilde "$key")"
      key="${key%.pub}"
      case "$seen" in *"|$key|"*) continue ;; esac
      seen="$seen|$key|"
      if [ -e "$key" ] || [ -e "$key.pub" ]; then continue; fi
      print_status "No SSH key $(tilde_path "$key"): generating ed25519 for \"$label\" (ssh-keygen asks for a passphrase)"
      mkdir -p -m 700 "$(dirname "$key")"
      ssh-keygen -t ed25519 -C "$email" -f "$key"
      new_keys="$new_keys$(tilde_path "$key.pub")
"
    done
  done 3<<LABELS
$(machine_identities)
LABELS

  # 2. Files
  write_generated "$GIT_XDG_DIR/identity" render_git_identity
  while IFS= read -r label; do
    [ -n "$label" ] && [ "$label" != "$def" ] || continue
    write_generated "$GIT_XDG_DIR/identity.$label" render_git_identity_label "$label"
  done <<LABELS
$(machine_identities)
LABELS
  if [ "$sign" = true ]; then
    write_generated "$GIT_XDG_DIR/allowed_signers" render_allowed_signers
  else
    print_status "git.sign is false: $(tilde_path "$GIT_XDG_DIR/allowed_signers") not written"
  fi

  # 3. The upload hint, only for a new key
  while IFS= read -r key; do
    [ -n "$key" ] || continue
    print_warning "New key $key: upload it to your git host as an authentication key and a signing key"
    print_warning "  (GitHub: https://github.com/settings/keys)"
  done <<KEYS
$new_keys
KEYS
}

# The docker CLI plugins come from the dev group, which a Mac can leave out. Link
# only the plugins that are installed.
install_docker_plugins() {
  print_status "Installing docker CLI plugins..."
  local prefix plugin
  prefix="$(brew --prefix)"
  for plugin in docker-compose docker-buildx; do
    if [ -x "$prefix/opt/$plugin/bin/$plugin" ]; then
      link_file "$prefix/opt/$plugin/bin/$plugin" "$HOME/.docker/cli-plugins/$plugin"
    else
      print_status "$plugin not installed; no docker CLI plugin link"
    fi
  done
}

# Repo defaults. The machine file can set kiri.cpu and kiri.memory (GB). The
# memory is a ceiling: the Kiri VM takes memory only when its containers need it.
KIRI_CPU_DEFAULT=8
KIRI_MEMORY_DEFAULT=16
KIRI_APP_BIN="/Applications/Kiri.app/Contents/MacOS/kiri"

# Kiri reads cpus and memory_mib from ~/.kiri/vm.json at each VM start. The Kiri
# app also writes this file (Settings > Resources), so change only these two keys.
# A VM restart stops the running containers, so only print the restart command.
install_kiri_resources() {
  [ -x "$KIRI_APP_BIN" ] || return 0
  if ! command -v jq >/dev/null 2>&1; then
    print_warning "jq not found on PATH — skipping the Kiri resources"
    return
  fi
  local cfg="$HOME/.kiri/vm.json"
  local cpu memory mib tmp running
  cpu="$(machine_get kiri.cpu "$KIRI_CPU_DEFAULT")"
  memory="$(machine_get kiri.memory "$KIRI_MEMORY_DEFAULT")"
  case "$cpu" in '' | *[!0-9]*) cpu="" ;; esac
  case "$memory" in '' | *[!0-9]*) memory="" ;; esac
  if [ -z "$cpu" ] || [ -z "$memory" ]; then
    print_warning "kiri.cpu and kiri.memory must be whole numbers — skipping the Kiri resources"
    return
  fi
  mib=$((memory * 1024))

  if [ "$(jq -r '"\(.cpus) \(.memory_mib)"' "$cfg" 2>/dev/null || true)" = "$cpu $mib" ]; then
    print_status "Kiri configured for ${cpu} CPU / ${memory}GB memory"
  else
    print_status "Setting the Kiri resources in $(tilde_path "$cfg"): ${cpu} CPU / ${memory}GB memory"
    mkdir -p "$(dirname "$cfg")"
    [ -f "$cfg" ] || printf '{}\n' >"$cfg"
    tmp="$(mktemp "$cfg.XXXXXX")"
    if jq --argjson cpus "$cpu" --argjson mib "$mib" '.cpus = $cpus | .memory_mib = $mib' "$cfg" >"$tmp"; then
      chmod 644 "$tmp"
      mv "$tmp" "$cfg"
    else
      rm -f "$tmp"
      print_warning "$(tilde_path "$cfg") is not valid JSON — skipping the Kiri resources"
      return
    fi
  fi

  # The awake VM keeps its values until its next start.
  running="$("$KIRI_APP_BIN" engine status --json 2>/dev/null |
    jq -r 'select(.awake == true) | "\(.cpus) \(.memory_bytes / 1048576 | floor)"' 2>/dev/null || true)"
  if [ -n "$running" ] && [ "$running" != "$cpu $mib" ]; then
    print_warning "Kiri runs with ${running%% *} CPU / $((${running#* } / 1024))GB. It applies ${cpu} CPU / ${memory}GB at its next VM start."
    print_warning "  To apply them now, run: kiri engine restart (this stops the running containers)"
  fi
}

install_fnm_node() {
  if ! command -v fnm >/dev/null 2>&1; then
    print_warning "fnm not found on PATH — skipping Node LTS install"
    return
  fi
  print_status "Installing latest Node.js LTS via fnm..."
  eval "$(fnm env --shell bash)"
  fnm install --lts
  fnm default lts-latest
  print_success "Node $(fnm exec --using=lts-latest -- node --version) set as fnm default"
}

# The installer is downloaded to a file first, so a failed download stops
# install.sh. The proof of an install is oh-my-zsh.sh, not the folder:
# install_zsh_plugins makes ~/.oh-my-zsh/custom also when Oh My Zsh is missing.
install_oh_my_zsh() {
  local omz="$HOME/.oh-my-zsh" tmp
  if [ -f "$omz/oh-my-zsh.sh" ]; then
    print_status "Oh My Zsh already installed"
    return 0
  fi
  if [ -e "$omz" ]; then
    print_error "$(tilde_path "$omz") exists, but has no oh-my-zsh.sh (an install that did not complete)."
    print_error "Move the folder away (keep its custom/ folder if you need it), then run ./install.sh again."
    return 1
  fi
  print_status "Installing Oh My Zsh..."
  tmp="$(mktemp "${TMPDIR:-/tmp}/oh-my-zsh-install.XXXXXX")"
  if ! curl -fsSL -o "$tmp" https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh; then
    rm -f "$tmp"
    print_error "The download of the Oh My Zsh installer failed. Run ./install.sh again."
    return 1
  fi
  sh "$tmp" --unattended
  rm -f "$tmp"
  if [ ! -f "$omz/oh-my-zsh.sh" ]; then
    print_error "The Oh My Zsh installer did not make $(tilde_path "$omz/oh-my-zsh.sh")."
    return 1
  fi
  print_success "Oh My Zsh installed"
}

# One `brew bundle install` reads the text of brewfiles (lib/common.sh) from stdin:
# core, the groups in the machine file, then the local Brewfile.
brew_sync() {
  local from
  from="core $(machine_groups | tr '\n' ' ')"
  [ ! -f "$BREWFILE_LOCAL" ] || from="$from+ $(tilde_path "$BREWFILE_LOCAL")"
  print_status "Installing Homebrew packages: ${from% }..."
  brewfiles | brew bundle install --file=-

  [ "$CLEANUP" -eq 0 ] || brew_cleanup
}

# --cleanup reads the same text as brew_sync (from stdin), so it never uninstalls
# a package of the selected groups or the local Brewfile. It stops when a group
# has no Brewfile. It shows the list first (recon check 12 shows the same) and
# removes only after a yes on the terminal.
brew_cleanup() {
  local problems line text out rc=0 list count
  problems="$(machine_group_problems)"
  if [ -n "$problems" ]; then
    while IFS= read -r line; do print_error "$line"; done <<PROBLEMS
$problems
PROBLEMS
    print_error "--cleanup stopped: it would remove the packages of a group that it cannot read."
    return 1
  fi
  text="$(brewfiles)"
  out="$(printf '%s\n' "$text" | brew bundle cleanup --file=- 2>&1)" || rc=$?
  list="$(printf '%s\n' "$out" | brew_cleanup_list)"
  if [ -z "$list" ]; then
    if [ "$rc" -ne 0 ]; then
      printf '%s\n' "$out"
      print_error "brew bundle cleanup failed (exit $rc). Nothing was removed."
      return 1
    fi
    print_status "No package to remove: each installed package is in a Brewfile."
    printf '%s\n' "$text" | brew bundle cleanup --force --file=- >/dev/null
    return 0
  fi
  count="$(printf '%s\n' "$list" | wc -l | tr -d ' ')"
  print_status "These $count packages and taps are in no Brewfile of this Mac:"
  printf '%s\n' "$list" | sed 's/^/  /'
  if [ ! -t 0 ]; then
    print_warning "--cleanup removes them only after a yes on a terminal. Nothing was removed."
    return 0
  fi
  if ! ask_yes_no "Remove them?" n; then
    print_status "Nothing was removed. To keep a package, add it to a Brewfile."
    return 0
  fi
  printf '%s\n' "$text" | brew bundle cleanup --force --file=-
}

install_zsh_plugins() {
  local custom_dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"

  mkdir -p "$custom_dir"

  clone_or_update() {
    local repo="$1"
    local dir="$2"

    if [ ! -d "$dir" ]; then
      print_status "Installing $(basename "$dir")..."
      git clone "$repo" "$dir"
      print_success "$(basename "$dir") installed"
    else
      print_status "Updating $(basename "$dir")..."
      if git -C "$dir" pull --ff-only --quiet; then
        print_success "$(basename "$dir") up to date"
      else
        print_warning "$(basename "$dir") could not fast-forward; leaving as-is"
      fi
    fi
  }

  clone_or_update https://github.com/zsh-users/zsh-autosuggestions "$custom_dir/zsh-autosuggestions"
  clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting "$custom_dir/zsh-syntax-highlighting"
  clone_or_update https://github.com/zsh-users/zsh-completions "$custom_dir/zsh-completions"
}

main() {
  CLEANUP=0
  local setup=0
  for arg in "$@"; do
    case "$arg" in
      --cleanup) CLEANUP=1 ;;
      --setup) setup=1 ;;
      -h|--help)
        echo "Usage: ./install.sh [--setup] [--cleanup]"
        echo "  --setup    Ask the machine questions again (package groups, git identities,"
        echo "             macOS settings) and write ~/.config/dotfiles/machine.conf."
        echo "             The current values are the defaults. The old file is kept as"
        echo "             machine.conf.bak.<epoch>."
        echo "  --cleanup  Uninstall Homebrew packages that are in no Brewfile of this Mac:"
        echo "             core, the groups in the machine file, ~/.config/homebrew/Brewfile.local."
        echo "             It shows the list first and asks (it needs a terminal)."
        echo "At the end, install.sh runs ./recon, which reports the remaining differences."
        exit 0
        ;;
      *)
        print_error "Unknown argument: $arg"
        exit 1
        ;;
    esac
  done

  print_status "Starting installation..."

  preflight
  machine_setup "$setup"
  machine_check
  require_brew

  install_local_files
  brew_sync

  install_docker_plugins
  install_kiri_resources
  install_fnm_node
  install_oh_my_zsh
  install_zsh_plugins
  install_zsh_config
  install_aliases
  install_git_config
  install_git_identities
  install_rex_config
  install_zed_config
  install_atuin_config
  install_starship_config
  install_ardia_config
  install_macos_defaults

  print_success "All dotfiles installed successfully!"
  print_warning "Restart your terminal to apply changes."

  run_recon
}

# Run main only when this file is executed. When a shell sources it, it only
# defines the functions and variables, so one step can run alone, for example the
# git files:
#   /bin/bash -c 'source ./install.sh; install_git_config; install_git_identities'
# Note: the source also turns on `set -euo pipefail` in that shell.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi
