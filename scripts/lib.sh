#!/usr/bin/env bash
# Shared helpers for every script in this repo.
# Must stay compatible with bash 3.2 (the version macOS ships), so:
# no associative arrays, no mapfile, no ${var,,}.

if [ -t 1 ]; then
  BOLD=$'\033[1m'; RED=$'\033[31m'; GREEN=$'\033[32m'
  YELLOW=$'\033[33m'; BLUE=$'\033[34m'; RESET=$'\033[0m'
else
  BOLD=''; RED=''; GREEN=''; YELLOW=''; BLUE=''; RESET=''
fi

step() { printf '\n%s==> %s%s\n' "$BLUE$BOLD" "$*" "$RESET"; }
info() { printf '    %s\n' "$*"; }
ok()   { printf '%s  [ok] %s%s\n' "$GREEN" "$*" "$RESET"; }
warn() { printf '%s  [!]  %s%s\n' "$YELLOW" "$*" "$RESET" >&2; }
die()  { printf '\n%s  [x]  %s%s\n\n' "$RED$BOLD" "$*" "$RESET" >&2; exit 1; }

# ask_yes_no "Question?"  -> returns 0 for yes, 1 for anything else
ask_yes_no() {
  local reply
  printf '%s%s [y/N] %s' "$BOLD" "$1" "$RESET"
  read -r reply </dev/tty || reply=''
  case "$reply" in y|Y|yes|YES|Yes) return 0 ;; *) return 1 ;; esac
}

# confirm_word WORD "what will happen"  -> exits unless the user types WORD exactly
confirm_word() {
  local word=$1 reply
  printf '\n%s%s%s\n' "$YELLOW$BOLD" "$2" "$RESET"
  printf '%sType %s (in capitals) to continue, anything else cancels: %s' "$BOLD" "$word" "$RESET"
  read -r reply </dev/tty || reply=''
  [ "$reply" = "$word" ] || die "Cancelled. Nothing was changed by this step."
}

# ask VAR "Prompt" "default"  -> sets VAR to the answer (or the default)
ask() {
  local __var=$1 __prompt=$2 __default=${3-} __reply
  if [ -n "$__default" ]; then
    printf '%s%s [%s]: %s' "$BOLD" "$__prompt" "$__default" "$RESET"
  else
    printf '%s%s: %s' "$BOLD" "$__prompt" "$RESET"
  fi
  read -r __reply </dev/tty || __reply=''
  [ -n "$__reply" ] || __reply=$__default
  eval "$__var=\$__reply"
}

require_root() {
  [ "$(id -u)" -eq 0 ] || die "This script needs root. Run it again with: sudo bash $0"
}

require_not_root() {
  [ "$(id -u)" -ne 0 ] || die "Run this as your normal user (it uses sudo itself when needed), not as root."
}

require_macos() {
  [ "$(uname -s)" = "Darwin" ] || die "This script is for macOS. Run it in the macOS Terminal app."
}

require_live_usb() {
  [ "$(uname -s)" = "Linux" ] || die "This script is for the Arch live USB."
  if [ ! -d /run/archiso ]; then
    die "This doesn't look like the Arch live USB (/run/archiso is missing). Boot the installer USB first."
  fi
}

require_installed_arch() {
  [ "$(uname -s)" = "Linux" ] || die "This script is for your installed Arch system."
  [ ! -d /run/archiso ] || die "You're on the live USB. Run this after rebooting into the installed system."
  command -v pacman >/dev/null 2>&1 || die "pacman not found. Is this really Arch?"
}

require_online() {
  local host=${1:-archlinux.org}
  curl -fsS --max-time 8 -o /dev/null "https://$host" 2>/dev/null || die "No internet connection (can't reach $host). Connect to Wi-Fi first."
}
