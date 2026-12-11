#!/usr/bin/env bash
# Runs INSIDE the new system (arch-chroot). Called by 04-configure.sh;
# don't run it by hand unless you know why.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/lib.sh"
. "$HERE/settings.env"

MAC_EFI="${DISK}p1"

step "Time zone and clock"
ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
hwclock --systohc
ok "$TIMEZONE"

step "Language and keyboard"
sed -i "s|^#\(${LOCALE} \)|\1|" /etc/locale.gen
sed -i 's|^#\(en_US.UTF-8 \)|\1|' /etc/locale.gen   # many programs expect it to exist
locale-gen
printf 'LANG=%s\n' "$LOCALE" >/etc/locale.conf
printf 'KEYMAP=%s\n' "$KEYMAP" >/etc/vconsole.conf
ok "LANG=$LOCALE, KEYMAP=$KEYMAP"

step "Computer name"
printf '%s\n' "$HOST_NAME" >/etc/hostname
cat >/etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   $HOST_NAME.localdomain $HOST_NAME
EOF
ok "$HOST_NAME"

step "Users"
if ! id "$USERNAME" >/dev/null 2>&1; then
  useradd -m -G wheel -s /bin/bash "$USERNAME"
fi
info "Set the password for '$USERNAME' (you log in with this; nothing shows while typing):"
until passwd "$USERNAME"; do warn "Try again."; done
info "Set the password for 'root' (the admin account; can be the same):"
until passwd root; do warn "Try again."; done
printf '%%wheel ALL=(ALL:ALL) ALL\n' >/etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel
visudo -cq || die "sudoers check failed"
ok "'$USERNAME' can use sudo"

step "Services"
systemctl enable NetworkManager iwd t2fanrd fstrim.timer systemd-timesyncd
ok "Wi-Fi (NetworkManager + iwd), fan control, SSD trim, time sync"

if [ "$ZRAM" = yes ]; then
  printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\n' >/etc/systemd/zram-generator.conf
  ok "zram swap (half of RAM, compressed)"
fi

step "Early keyboard support (apple-bce in the initramfs)"
# Loads the T2 driver early, so the built-in keyboard works for an encrypted
# disk prompt or an emergency shell.
if ! grep -q '^MODULES=(.*apple-bce' /etc/mkinitcpio.conf; then
  sed -i -E 's/^MODULES=\((.*)\)/MODULES=(apple-bce \1)/; s/^MODULES=\(apple-bce \)/MODULES=(apple-bce)/' /etc/mkinitcpio.conf
fi
grep '^MODULES=' /etc/mkinitcpio.conf | sed 's/^/    /'
mkinitcpio -P

step "GRUB bootloader"
efi_src=$(findmnt -no SOURCE /boot/efi || true)
[ -n "$efi_src" ] || die "/boot/efi is not mounted inside the chroot."
[ "$efi_src" != "$MAC_EFI" ] || die "/boot/efi is the Mac's EFI ($MAC_EFI). Refusing to install GRUB there."
[ "$(lsblk -no PARTLABEL "$efi_src")" = ARCHEFI ] || die "/boot/efi ($efi_src) is not the ARCHEFI partition. Refusing."
ok "/boot/efi = $efi_src (ARCHEFI)"

sed -i "s|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX=\"$KERNEL_PARAMS\"|" /etc/default/grub
sed -i 's|^GRUB_DISTRIBUTOR=.*|GRUB_DISTRIBUTOR="Arch"|' /etc/default/grub
grep '^GRUB_CMDLINE_LINUX=' /etc/default/grub | sed 's/^/    /'

# --removable  -> writes EFI/BOOT/BOOTX64.EFI, which the Mac boot picker finds as "EFI Boot"
# --no-nvram   -> leaves the Mac's boot settings alone, so macOS stays the default
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB --removable --no-nvram
grub-mkconfig -o /boot/grub/grub.cfg
[ -f /boot/efi/EFI/BOOT/BOOTX64.EFI ] || die "BOOTX64.EFI was not created. Scroll up for GRUB errors."
ok "GRUB installed to $efi_src:/EFI/BOOT/BOOTX64.EFI"
