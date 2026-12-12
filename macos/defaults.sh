#!/bin/bash
# macos/defaults.sh: the macOS settings of this repo (Finder, Dock, keyboard, trackpad).
#
# install.sh runs it only when the machine file has macos.defaults = true, and
# ./recon (check 13) compares the same list with this Mac. The values are those of
# the Mac where the list was made, so a run there changes nothing. A key that was
# not set there uses the macOS default and is not in the list.
#
# It writes a key only when the value on this Mac is different. Then it restarts
# Finder or the Dock when one of their keys changed. Keyboard and trackpad keys
# apply to apps that start after the change, some only after the next login.
# It runs with /bin/bash 3.2, so it uses no bash 4 features.

set -euo pipefail

# macos_settings: one setting per line: DOMAIN KEY TYPE VALUE. TYPE is a type of
# `defaults write` (bool, int, float, string). VALUE has no space.
macos_settings() {
  cat <<'EOF'
# Finder: hidden files, all file extensions, path bar and status bar, list view,
# new windows open the home folder.
com.apple.finder AppleShowAllFiles bool true
NSGlobalDomain AppleShowAllExtensions bool true
com.apple.finder ShowPathbar bool true
com.apple.finder ShowStatusBar bool true
com.apple.finder FXPreferredViewStyle string Nlsv
com.apple.finder NewWindowTarget string PfHm
# Dock: hides automatically, small icons with magnification, at the bottom,
# recent apps shown, spaces stay in their order.
com.apple.dock autohide bool true
com.apple.dock tilesize float 28
com.apple.dock magnification bool true
com.apple.dock orientation string bottom
com.apple.dock show-recents bool true
com.apple.dock mru-spaces bool false
# Keyboard: automatic capitals and the period after two spaces are on.
NSGlobalDomain NSAutomaticCapitalizationEnabled bool true
NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled bool true
# Trackpad: tap to click off (built-in and Bluetooth), three-finger drag off,
# secondary click on, tracking speed 2 (0 to 3), click pressure medium (1).
com.apple.AppleMultitouchTrackpad Clicking int 0
com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking int 0
com.apple.AppleMultitouchTrackpad TrackpadThreeFingerDrag bool false
com.apple.AppleMultitouchTrackpad TrackpadRightClick bool true
NSGlobalDomain com.apple.trackpad.scaling float 2
com.apple.AppleMultitouchTrackpad FirstClickThreshold int 1
EOF
}

# macos_setting_matches DOMAIN KEY TYPE VALUE: returns 0 when this Mac has VALUE.
# A key that is not set does not match. `defaults read` prints a bool as 1 or 0.
macos_setting_matches() {
  local current
  current="$(defaults read "$1" "$2" </dev/null 2>/dev/null)" || return 1
  case "$3" in
    bool)
      if [ "$4" = true ]; then [ "$current" = 1 ]; else [ "$current" = 0 ]; fi
      ;;
    float)
      case "$current" in "" | *[!0-9.-]*) return 1 ;; esac
      awk -v a="$current" -v b="$4" 'BEGIN { exit !(a + 0 == b + 0) }'
      ;;
    *) [ "$current" = "$4" ] ;;
  esac
}

# macos_apply: writes each key whose value is different, then restarts the apps.
macos_apply() {
  local domain key type value changed=0 total=0 restart="" other=0 app
  while read -r domain key type value; do
    case "$domain" in "" | "#"*) continue ;; esac
    total=$((total + 1))
    macos_setting_matches "$domain" "$key" "$type" "$value" && continue
    defaults write "$domain" "$key" "-$type" "$value" </dev/null
    print_success "Set $domain $key = $value"
    changed=$((changed + 1))
    # AppleShowAllExtensions is in NSGlobalDomain, but Finder reads it.
    case "$domain $key" in
      "com.apple.finder "* | "NSGlobalDomain AppleShowAllExtensions") restart="$restart Finder" ;;
      "com.apple.dock "*) restart="$restart Dock" ;;
      *) other=1 ;;
    esac
  done <<EOF
$(macos_settings)
EOF
  if [ "$changed" -eq 0 ]; then
    print_status "macOS settings: all $total keys have the values of macos/defaults.sh"
    return 0
  fi
  for app in Finder Dock; do
    case "$restart " in *" $app "*) killall "$app" 2>/dev/null || true ;; esac
  done
  print_success "macOS settings: $changed of $total keys changed"
  [ "$other" -eq 0 ] ||
    print_warning "Keyboard and trackpad settings apply to apps that start now, some after the next login."
}

# Run only when this file is executed. recon sources it for macos_settings and
# macos_setting_matches.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  if [ "$#" -gt 0 ]; then
    echo "Usage: macos/defaults.sh (no options). It writes the macOS settings of this file." >&2
    exit 2
  fi
  # shellcheck source=../lib/common.sh
  source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/common.sh"
  macos_apply
fi
