#!/usr/bin/env bash
# Live USB step 4: configure the new system and install the GRUB bootloader.
#
# Asks for anything missing from install.conf, then runs chroot-setup.sh
# inside the new system (arch-chroot). You'll be asked to set two passwords.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_DIR=$(cd "$SCRIPT_DIR/../.." && pwd)
. "$SCRIPT_DIR/../lib.sh"
. "$SCRIPT_DIR/install.conf"

require_live_usb
require_root

DISK=${DISK:-/dev/nvme0n1}
[ -x /mnt/usr/bin/pacman ] || die "No system found in /mnt. Run scripts/live/03-install.sh first."
efi_src=$(findmnt -no SOURCE /mnt/boot/efi 2>/dev/null || true)
[ -n "$efi_src" ] && [ "$efi_src" != "${DISK}p1" ] || die "/mnt/boot/efi must be the ARCHEFI partition (it is: '${efi_src:-nothing}')."

step "Settings"

while :; do
  [ -n "${USERNAME:-}" ] || ask USERNAME "Login name (lowercase, e.g. alex)" ""
  if printf '%s' "$USERNAME" | grep -Eq '^[a-z_][a-z0-9_-]{0,31}$' && [ "$USERNAME" != root ]; then break; fi
  warn "'$USERNAME' isn't valid: use lowercase letters, digits, - or _, starting with a letter."
  USERNAME=''
done

while :; do
  [ -n "${HOST_NAME:-}" ] || ask HOST_NAME "Computer name" "arch"
  if printf '%s' "$HOST_NAME" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9-]{0,62}$'; then break; fi
  warn "Use letters, digits and - only."
  HOST_NAME=''
done

while :; do
  if [ -z "${TIMEZONE:-}" ]; then
    info "Examples: Europe/London, Europe/Berlin, America/New_York, America/Los_Angeles, Asia/Tokyo, Australia/Sydney"
    ask TIMEZONE "Time zone" "UTC"
  fi
  if [ -f "/mnt/usr/share/zoneinfo/$TIMEZONE" ]; then break; fi
  warn "Unknown time zone '$TIMEZONE'. Region folders: $(ls /mnt/usr/share/zoneinfo | grep -E '^[A-Z][a-z]+$' | paste -sd' ')"
  TIMEZONE=''
done

while :; do
  [ -n "${LOCALE:-}" ] || ask LOCALE "Language/locale" "en_US.UTF-8"
  if grep -q "^#\?${LOCALE} " /mnt/etc/locale.gen; then break; fi
  warn "Locale '$LOCALE' not found in /etc/locale.gen (try en_US.UTF-8 or en_GB.UTF-8)."
  LOCALE=''
done

while :; do
  [ -n "${KEYMAP:-}" ] || ask KEYMAP "Console keyboard layout" "us"
  if find /usr/share/kbd/keymaps -name "${KEYMAP}.map.gz" | grep -q .; then break; fi
  warn "Unknown keymap '$KEYMAP' (common: us, uk, de, fr, es, it, dvorak)."
  KEYMAP=''
done

info "User: $USERNAME   Computer: $HOST_NAME   Time zone: $TIMEZONE"
info "Locale: $LOCALE   Keyboard: $KEYMAP   zram swap: ${ZRAM:-yes}"
info "Kernel parameters: ${KERNEL_PARAMS:-}"
ask_yes_no "Continue with these settings?" || die "Cancelled. Edit scripts/live/install.conf and run again."

step "Preparing the setup inside the new system"
mkdir -p /mnt/root/t2-setup
cp "$SCRIPT_DIR/chroot-setup.sh" "$SCRIPT_DIR/../lib.sh" /mnt/root/t2-setup/
{
  printf 'USERNAME=%q\n' "$USERNAME"
  printf 'HOST_NAME=%q\n' "$HOST_NAME"
  printf 'TIMEZONE=%q\n' "$TIMEZONE"
  printf 'LOCALE=%q\n' "$LOCALE"
  printf 'KEYMAP=%q\n' "$KEYMAP"
  printf 'KERNEL_PARAMS=%q\n' "${KERNEL_PARAMS:-}"
  printf 'ZRAM=%q\n' "${ZRAM:-yes}"
  printf 'DISK=%q\n' "$DISK"
} >/mnt/root/t2-setup/settings.env

arch-chroot /mnt bash /root/t2-setup/chroot-setup.sh
rm -rf /mnt/root/t2-setup

step "Copying this guide into your new home folder (for the after-install scripts)"
dest="/mnt/home/$USERNAME/arch-t2-macbook"
rm -rf "$dest"
cp -r "$REPO_DIR" "$dest"
arch-chroot /mnt chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/arch-t2-macbook"
ok "Copied to ~/arch-t2-macbook"

cat <<EOF

${GREEN}${BOLD}Arch is installed.${RESET}

    Now:
      umount -R /mnt
      reboot

    Pull out the USB stick when the screen goes black. Then hold Option (alt)
    at power-on and choose "EFI Boot" (without Option, macOS starts as usual).
    Log in as '$USERNAME' and run:

      bash ~/arch-t2-macbook/scripts/post/01-first-boot.sh

EOF
