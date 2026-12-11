#!/usr/bin/env bash
# Step 1 (macOS): check this Mac is suitable and show what you'll need.
# Read-only: this script changes nothing.
set -eu
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_macos

step "Checking your Mac"

arch=$(uname -m)
[ "$arch" = "x86_64" ] || die "This Mac is Apple Silicon ($arch). This guide is only for Intel Macs with the T2 chip. Look at Asahi Linux instead."
ok "Intel processor"

model=$(sysctl -n hw.model 2>/dev/null || echo unknown)
info "Model identifier: $model"

if system_profiler SPiBridgeDataType 2>/dev/null | grep -q "T2"; then
  ok "Apple T2 security chip found"
else
  die "No T2 chip found. This guide is for 2018-2020 Intel Macs with a T2 chip. Older Macs can use the normal Arch installer."
fi

macos_ver=$(sw_vers -productVersion)
info "macOS version: $macos_ver"

step "Power"
batt=$(pmset -g batt 2>/dev/null | grep -Eo '[0-9]+%' | head -1 || true)
if pmset -g batt 2>/dev/null | grep -q "AC Power"; then
  ok "Plugged in${batt:+ (battery $batt)}"
else
  warn "Running on battery${batt:+ ($batt)}. Plug in the charger before resizing disks or installing."
fi

step "Internal disk"
diskutil list internal
echo

store=$(diskutil apfs list 2>/dev/null | awk '/APFS Physical Store Disk:/ {print $NF}' | grep '^disk0s' | head -1 || true)
if [ -n "$store" ]; then
  ok "macOS lives in the APFS container on $store"
else
  warn "Couldn't find the APFS container on disk0. Check the list above."
fi

used_line=$(diskutil apfs list 2>/dev/null | grep -m1 "Capacity In Use By Volumes" || true)
[ -z "$used_line" ] || info "macOS ${used_line#*Capacity }"

if diskutil list internal | grep -qiE 'BOOTCAMP|Microsoft Basic Data'; then
  warn "Boot Camp (Windows) partition found. That's fine: this guide never touches it."
  warn "Never resize it, and never let any tool create a new partition table."
fi

if diskutil list internal | grep -qiE 'ARCHROOT|ARCHEFI|Linux Filesystem'; then
  warn "Linux partitions already exist (maybe from an earlier attempt)."
  warn "The partition script can reuse them, or see docs/uninstall.md to remove them first."
fi

if diskutil list internal | grep -qi '(free space)'; then
  ok "There is already some unallocated free space (see the list above)."
else
  info "No free space yet. scripts/macos/03-shrink-macos.sh will make some."
fi

step "FileVault"
fdesetup status 2>/dev/null || true
info "FileVault on is fine: macOS can still shrink an encrypted container."

step "Before you continue, you need"
cat <<'EOF'
    1. A full backup (Time Machine or similar). Resizing disks is normally safe,
       but a backup is the only real safety net.
    2. A USB stick (2 GB or bigger) for the installer. It will be erased.
       A USB-C adapter if the stick is USB-A.
    3. Recommended: a second USB stick (any format macOS can write) for a
       backup copy of the Wi-Fi firmware and this repo.
    4. Your Wi-Fi name and password.
    5. 1-2 hours.

    One-time firmware setting (has to be done by hand in Recovery):
      a. Shut down. Power on holding Cmd+R until the Apple logo appears.
      b. Pick your user and enter your password.
      c. Menu bar: Utilities > Startup Security Utility (password again).
      d. Secure Boot: "No Security".
      e. Allowed Boot Media: "Allow booting from external or removable media".
      f. Restart back into macOS.

    Next: bash scripts/macos/02-backup-wifi-firmware.sh
EOF
echo
