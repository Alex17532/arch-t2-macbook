#!/usr/bin/env bash
# Step 2 (macOS): save a backup copy of Apple's Wi-Fi/Bluetooth firmware.
#
# Linux needs Apple's Broadcom firmware, and that firmware only exists inside
# macOS. The installer USB normally copies it by itself, but if that fails a
# backup is what gets you online. This uses the official t2linux script.
# It only reads system files and writes ~/Downloads/firmware.tar.
set -eu
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_DIR=$(cd "$SCRIPT_DIR/../.." && pwd)
. "$SCRIPT_DIR/../lib.sh"

FIRMWARE_SCRIPT_URL="https://wiki.t2linux.org/tools/firmware.sh"
OUT="$HOME/Downloads/firmware.tar"

require_macos
require_online wiki.t2linux.org

step "Checking for Xcode Command Line Tools (the firmware script needs Python 3)"
if xcode-select -p >/dev/null 2>&1; then
  ok "Command Line Tools installed"
else
  warn "Command Line Tools are missing. A macOS window will pop up: click Install."
  xcode-select --install 2>/dev/null || true
  die "When the install has finished, run this script again."
fi

step "Downloading the t2linux firmware script"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "$FIRMWARE_SCRIPT_URL" -o "$tmp/firmware.sh" || die "Download failed. Check your internet."
ok "Downloaded $(wc -l <"$tmp/firmware.sh" | tr -d ' ') lines from $FIRMWARE_SCRIPT_URL"
info "You can read it first: open $tmp/firmware.sh (it is deleted when this script ends)."

if [ -f "$OUT" ]; then
  warn "$OUT already exists."
  if ask_yes_no "Replace it with a fresh copy?"; then
    mv "$OUT" "$OUT.old"
    info "Old copy kept as $OUT.old"
  else
    info "Keeping the existing file."
  fi
fi

if [ ! -f "$OUT" ]; then
  step "Creating the firmware archive"
  (cd "$tmp" && bash ./firmware.sh create_archive)
fi

[ -f "$OUT" ] || die "Expected $OUT but it wasn't created. Scroll up for errors."

step "Checking the archive"
listing=$(tar -tf "$OUT")
good=$(printf '%s\n' "$listing" | grep -c 'brcmfmac43.*apple' || true)
bad=$(printf '%s\n' "$listing" | grep -Ec 'C-43.*__s-|\.trx$' || true)
if [ "$good" -gt 0 ] && [ "$bad" -eq 0 ]; then
  ok "$good firmware files with the right Linux names, e.g.:"
  printf '%s\n' "$listing" | grep 'brcmfmac43' | head -5 | sed 's/^/      /'
else
  die "The archive has the wrong file names (raw Apple names or .trx files). That happens when Python 3 was missing. Install the Command Line Tools, delete $OUT and run this again."
fi

step "Copy to a second USB stick (recommended)"
info "Volumes currently mounted:"
ls -1 /Volumes | grep -v '^Macintosh HD' | sed 's/^/      /' || true
if ask_yes_no "Copy firmware.tar and this whole guide onto a USB stick now?"; then
  ask vol "Name of the USB volume (exactly as listed above)" ""
  dest="/Volumes/$vol"
  [ -n "$vol" ] && [ -d "$dest" ] || die "/Volumes/$vol not found."
  [ -w "$dest" ] || die "$dest is not writable. Format it as MS-DOS (FAT) or ExFAT in Disk Utility first."
  cp "$OUT" "$dest/firmware.tar"
  rsync -a --exclude '.git' "$REPO_DIR/" "$dest/arch-t2-macbook/"
  ok "Copied to $dest: firmware.tar and arch-t2-macbook/"
  info "Eject it in Finder before unplugging."
else
  info "Skipped. You can copy $OUT to a stick later in Finder."
fi

echo
ok "Done. Next: bash scripts/macos/03-shrink-macos.sh"
