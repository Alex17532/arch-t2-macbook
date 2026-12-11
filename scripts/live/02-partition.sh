#!/usr/bin/env bash
# Live USB step 2: create, format and mount the Linux partitions.
#
# Creates two NEW partitions inside the free space you made in macOS:
#   ARCHEFI   (1 GB, FAT32)  -> /boot/efi  Linux's own EFI partition for GRUB
#   ARCHROOT  (the rest)     -> /          Arch itself
#
# Safety rules this script enforces:
#   * never formats or mounts the Mac's EFI partition (nvme0n1p1)
#   * never touches APFS (macOS) or NTFS (Boot Camp) partitions
#   * never creates a new partition table; it only ADDS partitions
#   * checks afterwards that every existing partition is unchanged
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"
. "$SCRIPT_DIR/install.conf"

require_live_usb
require_root

DISK=${DISK:-/dev/nvme0n1}
EFI_SIZE=${EFI_SIZE:-1G}
ROOT_FS=${ROOT_FS:-ext4}
MAC_EFI="${DISK}p1"
MIN_FREE_GIB=20

case "$ROOT_FS" in ext4|btrfs) ;; *) die "ROOT_FS in install.conf must be ext4 or btrfs." ;; esac
[ -b "$DISK" ] || die "$DISK not found. Is this a T2 Mac with the internal SSD visible? (lsblk)"

label_devs() { lsblk -rpno PATH,PARTLABEL "$DISK" | awk -v l="$1" '$2==l {print $1}'; }
table() { sgdisk -p "$DISK" | awk '/^Number/ {f=1; next} f && NF'; }

# Refuse to format anything that looks like macOS, Windows or the Mac EFI.
assert_formattable() {
  local dev=$1 fs
  [ "$dev" != "$MAC_EFI" ] || die "$dev is the Mac's own EFI partition. Refusing."
  case "$dev" in "${DISK}p"[0-9]*) ;; *) die "$dev is not a partition of $DISK. Refusing." ;; esac
  fs=$(lsblk -no FSTYPE "$dev" 2>/dev/null || true)
  case "$fs" in
    apfs|hfsplus|ntfs) die "$dev contains $fs (macOS/Windows). Refusing." ;;
  esac
}

step "Current partitions on $DISK"
lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL "$DISK"

[ "$(lsblk -no FSTYPE "$MAC_EFI" 2>/dev/null)" = "vfat" ] \
  || die "$MAC_EFI is not the expected Mac EFI (vfat). The layout is unusual: stop and ask for help instead of guessing."

if findmnt /mnt >/dev/null 2>&1; then
  warn "Something is already mounted at /mnt (maybe from an earlier run)."
  findmnt -R /mnt || true
  ask_yes_no "Unmount it so we can start clean?" || die "Cancelled."
  umount -R /mnt
fi

efi_existing=$(label_devs ARCHEFI)
root_existing=$(label_devs ARCHROOT)
before=$(table)

if [ -z "$efi_existing" ] && [ -z "$root_existing" ]; then
  # ---------------------------------------------------------------- create
  ss=$(blockdev --getss "$DISK")
  free_sectors=$(sfdisk -F "$DISK" | awk 'NF>=4 && $1 ~ /^[0-9]+$/ && $3 ~ /^[0-9]+$/ { if ($3 > m) m = $3 } END { print m + 0 }')
  free_gib=$(( free_sectors * ss / 1024 / 1024 / 1024 ))
  step "Free space"
  sfdisk -F "$DISK" | sed 's/^/    /'
  info "Largest free block: ${free_gib} GiB"
  [ "$free_gib" -ge "$MIN_FREE_GIB" ] || die "Need at least ${MIN_FREE_GIB} GiB of free space. Shrink macOS first (scripts/macos/03-shrink-macos.sh)."

  confirm_word PARTITION "Two NEW partitions will be created in the ${free_gib} GiB of free space: ARCHEFI (${EFI_SIZE}) and ARCHROOT (the rest). Existing partitions are not modified."

  step "Creating partitions"
  sgdisk -n "0:0:+${EFI_SIZE}" -t 0:ef00 -c 0:ARCHEFI "$DISK"
  sgdisk -n 0:0:0 -t 0:8304 -c 0:ARCHROOT "$DISK"
  partprobe "$DISK" || true
  udevadm settle

  after=$(table)
  changed=$(grep -Fxv -f <(printf '%s\n' "$after") <(printf '%s\n' "$before") || true)
  if [ -n "$changed" ]; then
    printf '%s\n' "$changed" >&2
    die "An existing partition entry changed unexpectedly (shown above). STOP and do not reboot until you've asked for help."
  fi
  ok "All existing partitions unchanged"
  efi_dev=$(label_devs ARCHEFI)
  root_dev=$(label_devs ARCHROOT)
else
  # ---------------------------------------------------------------- reuse
  [ "$(printf '%s\n' "$efi_existing" | grep -c .)" -eq 1 ] && [ "$(printf '%s\n' "$root_existing" | grep -c .)" -eq 1 ] \
    || die "Found an incomplete or duplicated ARCHEFI/ARCHROOT set. Remove the old Linux partitions from macOS (docs/uninstall.md) and start again."
  efi_dev=$efi_existing
  root_dev=$root_existing
  warn "Linux partitions already exist: ARCHEFI=$efi_dev ARCHROOT=$root_dev"
  info "They'll be reused and wiped (anything installed on them before is lost)."
fi

[ -n "$efi_dev" ] && [ -n "$root_dev" ] || die "Couldn't find the new partitions. Run 'lsblk -o NAME,PARTLABEL' to check."
assert_formattable "$efi_dev"
assert_formattable "$root_dev"
[ "$efi_dev" != "$root_dev" ] || die "ARCHEFI and ARCHROOT resolved to the same device. Refusing."

lsblk -o NAME,SIZE,FSTYPE,PARTLABEL "$efi_dev" "$root_dev"
confirm_word FORMAT "Format $efi_dev as FAT32 (ARCHEFI) and $root_dev as $ROOT_FS (ARCHROOT)?"

step "Formatting"
mkfs.fat -F 32 -n ARCHEFI "$efi_dev"
if [ "$ROOT_FS" = "btrfs" ]; then
  mkfs.btrfs -f -L archroot "$root_dev"
else
  mkfs.ext4 -F -L archroot "$root_dev"
fi
ok "Formatted"

step "Mounting"
if [ "$ROOT_FS" = "btrfs" ]; then
  mount "$root_dev" /mnt
  for sv in @ @home @log @pkg; do btrfs subvolume create "/mnt/$sv" >/dev/null; done
  umount /mnt
  opts="noatime,compress=zstd"
  mount -o "$opts,subvol=@" "$root_dev" /mnt
  mount --mkdir -o "$opts,subvol=@home" "$root_dev" /mnt/home
  mount --mkdir -o "$opts,subvol=@log" "$root_dev" /mnt/var/log
  mount --mkdir -o "$opts,subvol=@pkg" "$root_dev" /mnt/var/cache/pacman/pkg
else
  mount "$root_dev" /mnt
fi
mount --mkdir "$efi_dev" /mnt/boot/efi

efi_src=$(findmnt -no SOURCE /mnt/boot/efi)
if [ "$efi_src" = "$MAC_EFI" ] || [ "$efi_src" != "$efi_dev" ]; then
  umount -R /mnt
  die "/mnt/boot/efi is $efi_src, not $efi_dev. Unmounted everything for safety."
fi

findmnt -R /mnt
ok "Root on $root_dev, Linux EFI on $efi_dev (the Mac EFI $MAC_EFI is untouched)"
echo
info "Next: bash scripts/live/03-install.sh"
