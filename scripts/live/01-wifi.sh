#!/usr/bin/env bash
# Live USB step 1: get Wi-Fi working and connect.
#
# Tries, in order: firmware already loaded -> apple-bcm-firmware-fetcher ->
# firmware.tar from a second USB stick. Then connects with iwd.
set -eu
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_live_usb
require_root

wifi_iface() {
  local d
  for d in /sys/class/net/*; do
    [ -d "$d/wireless" ] && { basename "$d"; return 0; }
  done
  return 1
}

reload_driver() {
  info "Reloading the Wi-Fi driver..."
  modprobe -r brcmfmac_wcc 2>/dev/null || true
  modprobe -r brcmfmac 2>/dev/null || true
  modprobe brcmfmac
  sleep 4
  systemctl restart iwd
  sleep 3
}

if curl -fsS --max-time 5 -o /dev/null https://archlinux.org 2>/dev/null; then
  ok "Already online. Nothing to do."
  timedatectl set-ntp true
  exit 0
fi

step "Looking for the Wi-Fi card"
if iface=$(wifi_iface); then
  ok "Wi-Fi interface: $iface"
else
  warn "No Wi-Fi interface yet. Trying to fetch Apple's firmware from the macOS partition..."
  if command -v apple-bcm-firmware-fetcher >/dev/null 2>&1; then
    apple-bcm-firmware-fetcher || warn "The fetcher reported a problem."
    reload_driver
  fi
fi

if ! iface=$(wifi_iface); then
  warn "Still no Wi-Fi. Looking for firmware.tar on another USB stick..."
  mnt=/tmp/fwusb
  mkdir -p "$mnt"
  found=''
  [ ! -f /tmp/firmware.tar ] || found='/tmp/firmware.tar (already copied)'
  [ -n "$found" ] || for part in $(lsblk -rpno NAME,TYPE | awk '$2=="part" {print $1}' | grep -v nvme); do
    if mount -o ro "$part" "$mnt" 2>/dev/null; then
      for f in "$mnt/firmware.tar" "$mnt"/*/firmware.tar; do
        if [ -f "$f" ]; then cp "$f" /tmp/firmware.tar; found=$part; break; fi
      done
      umount "$mnt"
    fi
    [ -z "$found" ] || break
  done
  [ -n "$found" ] || die "No firmware.tar found. Plug in the stick from scripts/macos/02-backup-wifi-firmware.sh (or use USB tethering from a phone) and run this again."
  ok "Found firmware.tar on $found"
  tar -xC /lib/firmware/brcm -f /tmp/firmware.tar
  reload_driver
  iface=$(wifi_iface) || die "Wi-Fi still not detected. Run: journalctl -k --grep=brcmfmac  ('error -2' = missing firmware). See docs/troubleshooting.md."
fi

journalctl -k --grep='brcmfmac.*Firmware' --no-pager 2>/dev/null | tail -1 || true

step "Connecting $iface"
if ! iwctl station "$iface" show >/dev/null 2>&1; then
  warn "iwd doesn't see $iface yet (\"No station\"). Restarting iwd..."
  systemctl restart iwd
  sleep 3
fi
iwctl station "$iface" scan || true
sleep 4
iwctl station "$iface" get-networks || true

ask ssid "Wi-Fi network name (exactly as shown, case matters)" ""
[ -n "$ssid" ] || die "No network name given."
printf '%sWi-Fi password (leave empty for an open network): %s' "$BOLD" "$RESET"
read -rs pass </dev/tty || pass=''
echo

if [ -n "$pass" ]; then
  iwctl --passphrase "$pass" station "$iface" connect "$ssid" || true
else
  iwctl station "$iface" connect "$ssid" || true
fi
unset pass

info "Waiting for an internet connection..."
for _ in $(seq 1 20); do
  if curl -fsS --max-time 4 -o /dev/null https://archlinux.org 2>/dev/null; then
    ok "Online!"
    timedatectl set-ntp true
    ok "Clock syncing over the network"
    echo
    info "Next: bash scripts/live/02-partition.sh"
    exit 0
  fi
  sleep 2
done
die "Couldn't get online. Check the name and password and run this again. 'iwctl station $iface show' shows the state."
