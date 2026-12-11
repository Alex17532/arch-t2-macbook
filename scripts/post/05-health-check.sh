#!/usr/bin/env bash
# Read-only check of everything T2-related. Changes nothing; safe to run any time.
# Paste its output when asking for help.
set -uo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_installed_arch

pass=0; fail=0
good() { ok "$*"; pass=$((pass + 1)); }
bad()  { warn "$*"; fail=$((fail + 1)); }

step "System"
info "Model:  $(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)"
info "Kernel: $(uname -r)"
case "$(uname -r)" in *t2*|*cachyos*) good "T2-capable kernel" ;; *) bad "Kernel has no T2 support: pick linux-t2 in GRUB" ;; esac
lsmod | grep -q '^apple_bce' && good "apple-bce loaded (keyboard, trackpad, audio)" || bad "apple-bce not loaded"

step "Disks and boot"
lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS /dev/nvme0n1
efi=$(findmnt -no SOURCE /boot/efi 2>/dev/null || true)
if [ -z "$efi" ]; then
  bad "/boot/efi not mounted"
elif [ "$efi" = /dev/nvme0n1p1 ]; then
  bad "/boot/efi is the MAC'S EFI (nvme0n1p1). Do not run grub-install until this is fixed!"
else
  good "/boot/efi is $efi (not the Mac's EFI)"
fi
if [ ! -x /boot/efi ]; then
  info "Can't look inside /boot/efi as a normal user (that's normal). Run with sudo to check the bootloader file."
elif [ -f /boot/efi/EFI/BOOT/BOOTX64.EFI ]; then
  good "Bootloader present (EFI/BOOT/BOOTX64.EFI)"
else
  bad "No EFI/BOOT/BOOTX64.EFI on /boot/efi"
fi
info "Kernel command line: $(cat /proc/cmdline)"
grep -q 'intel_iommu=on' /proc/cmdline && good "intel_iommu=on set" || bad "intel_iommu=on missing from kernel parameters"

step "Wi-Fi and Bluetooth"
n=$(find /usr/lib/firmware/brcm -name 'brcmfmac43*apple*' 2>/dev/null | wc -l)
[ "$n" -gt 0 ] && good "$n Apple Wi-Fi firmware files" || bad "No Apple Wi-Fi firmware: sudo apple-bcm-firmware-fetcher"
ls -d /sys/class/net/*/wireless >/dev/null 2>&1 && good "Wi-Fi interface present" || bad "No Wi-Fi interface"
systemctl is-active -q NetworkManager && good "NetworkManager running" || bad "NetworkManager not running"
[ -f /etc/NetworkManager/conf.d/wifi_backend.conf ] && grep -q iwd /etc/NetworkManager/conf.d/wifi_backend.conf \
  && good "NetworkManager uses iwd" || bad "NetworkManager not set to iwd backend"
curl -fsS --max-time 5 -o /dev/null https://archlinux.org 2>/dev/null && good "Internet works" || bad "No internet"
if systemctl list-unit-files bluetooth.service >/dev/null 2>&1; then
  systemctl is-active -q bluetooth && good "Bluetooth running" || info "Bluetooth installed but off"
fi

step "Fans, sound, Touch Bar"
systemctl is-active -q t2fanrd && good "t2fanrd (fan control) running" || bad "t2fanrd not running: sudo systemctl enable --now t2fanrd"
if command -v aplay >/dev/null 2>&1; then
  aplay -l 2>/dev/null | grep -qi apple && good "Apple audio device found" || bad "No Apple audio device (is apple-t2-audio-config installed?)"
fi
pacman -Q apple-t2-audio-config >/dev/null 2>&1 && good "apple-t2-audio-config installed" || bad "apple-t2-audio-config missing"
pacman -Q tiny-dfr >/dev/null 2>&1 && good "Touch Bar driver installed" || info "Touch Bar driver not installed (scripts/post/04-t2-extras.sh)"

step "GPU"
lspci -k 2>/dev/null | grep -A2 -E 'VGA|Display' | sed 's/^/    /'

echo
printf '%s%d passed, %d problems%s\n' "$BOLD" "$pass" "$fail" "$RESET"
[ "$fail" -eq 0 ] || info "See docs/troubleshooting.md for fixes."
