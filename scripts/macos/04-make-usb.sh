#!/usr/bin/env bash
# Step 4 (macOS): download the T2 Arch ISO and write it to a USB stick.
#
# Usage:
#   bash scripts/macos/04-make-usb.sh                 # downloads the latest ISO
#   bash scripts/macos/04-make-usb.sh path/to/file.iso  # uses an ISO you already have
#
# The ISO comes from t2linux/archiso-t2: normal Arch, plus the T2 kernel so the
# keyboard, trackpad and Wi-Fi work in the installer.
set -eu
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

API="https://api.github.com/repos/t2linux/archiso-t2/releases/latest"
RELEASES="https://github.com/t2linux/archiso-t2/releases/latest"

require_macos

iso=${1-}

if [ -z "$iso" ]; then
  require_online github.com
  step "Looking up the latest T2 Arch ISO"
  json=$(curl -fsSL "$API") || die "Couldn't reach GitHub. Download the .iso yourself from $RELEASES and run: bash $0 ~/Downloads/FILE.iso"
  urls=$(printf '%s\n' "$json" | grep -o '"browser_download_url": *"[^"]*"' | sed 's/.*"\(https[^"]*\)"/\1/')
  iso_url=$(printf '%s\n' "$urls" | grep '\.iso$' | head -1 || true)
  sum_url=$(printf '%s\n' "$urls" | grep -iE 'sha256' | head -1 || true)
  [ -n "$iso_url" ] || die "No .iso found in the latest release. Download it by hand from $RELEASES and pass its path to this script."
  name=$(basename "$iso_url")
  iso="$HOME/Downloads/$name"
  info "Latest: $name"
  if [ -f "$iso" ]; then
    ok "Already downloaded: $iso (resuming if incomplete)"
  fi
  step "Downloading to ~/Downloads (about 1-2 GB)"
  curl -fL -C - --progress-bar "$iso_url" -o "$iso" || die "Download failed. Run the script again to resume."
  ok "Downloaded $iso"

  if [ -n "$sum_url" ]; then
    step "Checking the download is not corrupted (SHA-256)"
    expected=$(curl -fsSL "$sum_url" | grep "$name" | awk '{print $1}' | head -1 || true)
    [ -n "$expected" ] || expected=$(curl -fsSL "$sum_url" | awk 'NR==1 {print $1}')
    actual=$(shasum -a 256 "$iso" | awk '{print $1}')
    if [ "$expected" = "$actual" ]; then
      ok "Checksum matches"
    else
      die "Checksum mismatch: the file is damaged. Delete $iso and run this again."
    fi
  else
    info "The release has no checksum file, so skipping verification."
  fi
fi

[ -f "$iso" ] || die "File not found: $iso"

step "Plug in the USB stick you want to ERASE, then press Enter"
read -r _ </dev/tty || true
diskutil list external physical || true

ask disk "Which disk is the USB stick? (e.g. disk4)" ""
disk=${disk#/dev/}
case "$disk" in
  disk[0-9]|disk[0-9][0-9]) ;;
  *) die "Enter the disk name like disk4 (whole disk, no 's1' at the end)." ;;
esac
[ "$disk" != "disk0" ] || die "disk0 is your Mac's internal SSD. Never write to it."
diskutil list external physical | grep -q "^/dev/$disk " \
  || die "/dev/$disk is not an external physical disk. Refusing to touch it."

size=$(diskutil info "$disk" | awk -F: '/Disk Size/ {sub(/^ +/,"",$2); print $2; exit}')
media=$(diskutil info "$disk" | awk -F: '/Media Name/ {sub(/^ +/,"",$2); print $2; exit}')
info "Selected: /dev/$disk  $media  $size"

confirm_word ERASE "EVERYTHING on /dev/$disk ($media, $size) will be erased and replaced with the installer."

step "Writing the installer (takes a few minutes; press Ctrl+T to see progress)"
sudo diskutil unmountDisk "/dev/$disk"
sudo dd if="$iso" of="/dev/r$disk" bs=1m
sync
ok "Written."
diskutil eject "/dev/$disk" >/dev/null 2>&1 || true
info "You can unplug the stick. If macOS says the disk is not readable, click Ignore: that's normal."

cat <<'EOF'

    Next: boot the installer.
      1. Shut down the Mac with the stick plugged in.
      2. Power on holding the Option (alt) key.
      3. Pick the orange "EFI Boot" icon (if there are two, try the right one first).
      4. Pick the default Arch entry. You'll get a root@archiso prompt.
    Then follow docs/3-install.md.
EOF
