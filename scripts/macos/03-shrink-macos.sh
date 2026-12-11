#!/usr/bin/env bash
# Step 3 (macOS): shrink the macOS APFS container to free space for Linux.
#
# Uses macOS's own `diskutil apfs resizeContainer`, which is the only safe way
# to shrink APFS. (Disk Utility's Partition button often fails on T2 Macs, and
# Linux tools must never resize APFS.) Your files are not deleted.
set -eu
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_macos

GB=1000000000
MIN_LINUX_GB=20
SAFETY_GB=20   # macOS needs room to breathe and update

step "Current layout of the internal disk"
diskutil list internal

store=$(diskutil apfs list | awk '/APFS Physical Store Disk:/ {print $NF}' | grep '^disk0s' | head -1 || true)
[ -n "$store" ] || die "Couldn't find macOS's APFS container on disk0."

# Pick the container block that belongs to our physical store.
block=$(diskutil apfs list | awk -v s="$store" '
  /^\+-- Container / { if (found) exit; buf="" }
  { buf = buf $0 "\n" }
  /APFS Physical Store Disk:/ && $NF==s { found=1 }
  END { if (found) printf "%s", buf }
')
[ -n "$block" ] || die "Couldn't read the APFS container details for $store."

# First all-digit field on the line is the size in bytes.
first_number() { awk -v k="$1" 'index($0,k) { for (i=1;i<=NF;i++) if ($i ~ /^[0-9]+$/) { print $i; exit } }'; }
size_b=$(printf '%s\n' "$block" | first_number "Size (Capacity Ceiling):" | head -1)
used_b=$(printf '%s\n' "$block" | first_number "Capacity In Use By Volumes:" | head -1)
case "$size_b$used_b" in *[!0-9]*|'') die "Couldn't read the container size. Run 'diskutil apfs list' and resize by hand (see docs/1-prepare-macos.md).";; esac

size_gb=$((size_b / GB))
used_gb=$(( (used_b + GB - 1) / GB ))
min_gb=$((used_gb + SAFETY_GB))
suggest_gb=$((used_gb + 30))

echo
info "APFS container:        $store"
info "Container size now:    ${size_gb} GB"
info "Used by macOS:         ${used_gb} GB"
info "Smallest safe size:    ${min_gb} GB  (used + ${SAFETY_GB} GB)"
info "Suggested macOS size:  ${suggest_gb} GB  -> leaves $((size_gb - suggest_gb)) GB for Linux"
echo
info "Linux needs at least ${MIN_LINUX_GB} GB; 60 GB or more is comfortable."
info "If free space already exists (see '(free space)' above) you may not need this."
echo

ask target "New size for macOS in GB (number only)" "$suggest_gb"
case "$target" in ''|*[!0-9]*) die "Please enter a whole number, like $suggest_gb.";; esac
[ "$target" -ge "$min_gb" ] || die "${target} GB is too small. macOS needs at least ${min_gb} GB."
[ "$target" -lt "$size_gb" ] || die "${target} GB is not smaller than the current ${size_gb} GB, so nothing to do."
linux_gb=$((size_gb - target))
[ "$linux_gb" -ge "$MIN_LINUX_GB" ] || die "That only frees ${linux_gb} GB. Linux needs at least ${MIN_LINUX_GB} GB."

if ! pmset -g batt | grep -q "AC Power"; then
  warn "You're on battery. Plug in the charger first."
  ask_yes_no "Continue anyway?" || die "Cancelled."
fi

confirm_word SHRINK "macOS ($store) will shrink from ${size_gb} GB to ${target} GB, freeing about ${linux_gb} GB. Have you made a backup?"

step "Resizing (the Mac may seem frozen for a minute or two: don't interrupt it)"
sudo diskutil apfs resizeContainer "$store" "${target}g"

step "New layout"
diskutil list internal
if diskutil list internal | grep -qi '(free space)'; then
  ok "Free space created. Next: bash scripts/macos/04-make-usb.sh"
else
  warn "No '(free space)' line shown. Scroll up for errors before continuing."
fi
