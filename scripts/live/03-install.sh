#!/usr/bin/env bash
# Live USB step 3: install Arch with the T2 kernel onto /mnt.
#
# Adds the arch-mact2 package repo (T2 kernel + Mac tools), runs pacstrap,
# writes /etc/fstab and copies the Wi-Fi firmware into the new system.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"
. "$SCRIPT_DIR/install.conf"

require_live_usb
require_root
require_online

DISK=${DISK:-/dev/nvme0n1}
MAC_EFI="${DISK}p1"
MACT2_SERVER="https://mirror.funami.tech/arch-mact2/os/x86_64"

PACKAGES=(
  base base-devel
  linux-t2 linux-t2-headers          # kernel with T2 support (keyboard, trackpad, audio, Wi-Fi)
  linux-firmware intel-ucode
  apple-t2-audio-config              # makes the built-in speakers/mics work
  apple-bcm-firmware-fetcher         # re-fetches Wi-Fi firmware from macOS if ever needed
  t2fanrd                            # fan control (otherwise fans are loud or off)
  arch-mact2-mirrorlist
  grub efibootmgr
  networkmanager iwd                 # NetworkManager using iwd for Wi-Fi
  sudo nano vim
)
[ "${ROOT_FS:-ext4}" != btrfs ] || PACKAGES+=(btrfs-progs)
[ "${ZRAM:-yes}" != yes ] || PACKAGES+=(zram-generator)
# shellcheck disable=SC2206  # word splitting is intended
[ -z "${EXTRA_PACKAGES:-}" ] || PACKAGES+=($EXTRA_PACKAGES)

step "Checking the target is mounted correctly"
findmnt /mnt >/dev/null || die "/mnt is not mounted. Run scripts/live/02-partition.sh first."
efi_src=$(findmnt -no SOURCE /mnt/boot/efi 2>/dev/null || true)
[ -n "$efi_src" ] || die "/mnt/boot/efi is not mounted. Run scripts/live/02-partition.sh first."
[ "$efi_src" != "$MAC_EFI" ] || die "The Mac's EFI ($MAC_EFI) is mounted at /mnt/boot/efi. Unmount it: umount -R /mnt"
[ "$(lsblk -no PARTLABEL "$efi_src")" = ARCHEFI ] || die "/mnt/boot/efi ($efi_src) is not the ARCHEFI partition."
ok "/ = $(findmnt -no SOURCE /mnt), /boot/efi = $efi_src"

step "Making sure the T2 package repo (arch-mact2) is enabled on the live USB"
if grep -q '^\[arch-mact2\]' /etc/pacman.conf; then
  ok "Already enabled"
else
  printf '\n[arch-mact2]\nServer = %s\nSigLevel = Never\n' "$MACT2_SERVER" >>/etc/pacman.conf
  ok "Added"
fi

step "Updating the package keyring (avoids 'invalid signature' errors on older ISOs)"
pacman -Sy --noconfirm --needed archlinux-keyring

step "Installing packages (this takes a while)"
printf '%s\n' "${PACKAGES[*]}" | fold -s -w 72 | sed 's/^/    /'
pacstrap -K /mnt "${PACKAGES[@]}"
ok "Packages installed"

step "Enabling the T2 repo in the new system"
if ! grep -q '^\[arch-mact2\]' /mnt/etc/pacman.conf; then
  if [ -f /mnt/etc/pacman.d/arch-mact2-mirrorlist ]; then
    printf '\n[arch-mact2]\nInclude = /etc/pacman.d/arch-mact2-mirrorlist\nSigLevel = Never\n' >>/mnt/etc/pacman.conf
  else
    printf '\n[arch-mact2]\nServer = %s\nSigLevel = Never\n' "$MACT2_SERVER" >>/mnt/etc/pacman.conf
  fi
fi
grep -A2 '^\[arch-mact2\]' /mnt/etc/pacman.conf | sed 's/^/    /'
# Nice-to-haves: colour output and parallel downloads
sed -i -e 's/^#Color/Color/' -e 's/^#ParallelDownloads.*/ParallelDownloads = 5/' /mnt/etc/pacman.conf

step "Writing /etc/fstab"
genfstab -U /mnt >/mnt/etc/fstab
sed 's/^/    /' /mnt/etc/fstab

step "Copying the Wi-Fi firmware into the new system"
mkdir -p /mnt/usr/lib/firmware/brcm
cp -n /usr/lib/firmware/brcm/*4364* /mnt/usr/lib/firmware/brcm/ 2>/dev/null || true
cp -n /usr/lib/firmware/brcm/*4377* /mnt/usr/lib/firmware/brcm/ 2>/dev/null || true
cp -n /usr/lib/firmware/brcm/*4355* /mnt/usr/lib/firmware/brcm/ 2>/dev/null || true
[ ! -f /tmp/firmware.tar ] || tar -xC /mnt/usr/lib/firmware/brcm -f /tmp/firmware.tar
n=$(find /mnt/usr/lib/firmware/brcm -name 'brcmfmac43*apple*' | wc -l)
if [ "$n" -gt 0 ]; then
  ok "$n Apple Wi-Fi firmware files in the new system"
else
  warn "No Apple Wi-Fi firmware copied. After install run: sudo apple-bcm-firmware-fetcher"
fi

step "Wi-Fi backend: NetworkManager with iwd (wpa_supplicant has known bugs on these Macs)"
mkdir -p /mnt/etc/NetworkManager/conf.d
printf '[device]\nwifi.backend=iwd\n' >/mnt/etc/NetworkManager/conf.d/wifi_backend.conf

echo
ok "Base system installed."
info "Next: bash scripts/live/04-configure.sh"
