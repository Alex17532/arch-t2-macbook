# 3. Install Arch (on the live USB)

You're at the `root@archiso ~ #` prompt. Everything here runs as root, so there's no `sudo`.

> **Tip:** the text is tiny on a Retina screen. Run `setfont ter-132b` to make it bigger.

## Get the scripts

### Option A: from your second USB stick (recommended)

If `02-backup-wifi-firmware.sh` copied the guide and `firmware.tar` to a second stick:

```bash
lsblk                                   # find the stick, e.g. sdb with a partition sdb1
mkdir /tmp/usb && mount /dev/sdb1 /tmp/usb
cp -r /tmp/usb/arch-t2-macbook /root/
cp /tmp/usb/firmware.tar /tmp/
umount /tmp/usb
cd /root/arch-t2-macbook
```

### Option B: no second stick

Connect to Wi-Fi by hand, then download the guide:

```bash
iwctl station wlan0 scan
iwctl station wlan0 get-networks
iwctl station wlan0 connect "YOUR-WIFI-NAME"     # it asks for the password
ping -c 3 archlinux.org                          # Ctrl+C to stop

curl -L https://github.com/Alex17532/arch-t2-macbook/archive/refs/heads/main.tar.gz | tar xz
cd arch-t2-macbook-main
```

If `wlan0` doesn't exist, see [Wi-Fi not detected](troubleshooting.md#wi-fi-not-detected-no-wlan0).
A phone with **USB tethering** is a good fallback: plug it in and turn tethering on, and it just works.

## Optional: edit the settings

```bash
nano scripts/live/install.conf
```

You can set your username, time zone, language, keyboard layout, `ext4` or `btrfs`, and extra packages.
Anything you leave empty is asked for during the install. Save with Ctrl+O, Enter, then exit with Ctrl+X.

## Run the installer

```bash
bash scripts/live/install-all.sh
```

It runs four steps. Each one stops and asks before anything destructive, and you can also run
them one at a time:

### 01-wifi.sh: Wi-Fi

If you're already online it does nothing. Otherwise it:
1. looks for the Wi-Fi card,
2. if there's none, runs `apple-bcm-firmware-fetcher` (copies the firmware from the macOS partition),
3. if there's still none, finds `firmware.tar` on a USB stick and loads it,
4. lists networks, asks for the name and password, and connects with iwd.

### 02-partition.sh: partitions

Creates **two new partitions in the free space only**:

| Partition | Size | Format | Mounted at | Purpose |
|---|---|---|---|---|
| ARCHEFI | 1 GB | FAT32 | `/boot/efi` | Linux's own EFI partition for GRUB |
| ARCHROOT | the rest | ext4 (or btrfs) | `/` | Arch itself |

Safety checks:
- it refuses to run unless `nvme0n1p1` is the expected Mac EFI;
- it only **adds** partitions (`sgdisk -n`), then compares the partition table before and after to prove
  nothing else changed;
- it refuses to format anything that is the Mac EFI, APFS, HFS+ or NTFS;
- after mounting, it checks `/mnt/boot/efi` is the new ARCHEFI partition and not `nvme0n1p1`.

You'll type `PARTITION` and then `FORMAT` to confirm. If ARCHEFI and ARCHROOT already exist from an
earlier attempt, it offers to reuse them.

### 03-install.sh: base system

- Enables the `arch-mact2` repo, which holds the T2 kernel and Mac tools.
- Installs: `base base-devel linux-t2 linux-t2-headers linux-firmware intel-ucode apple-t2-audio-config
  apple-bcm-firmware-fetcher t2fanrd arch-mact2-mirrorlist grub efibootmgr networkmanager iwd sudo nano vim`,
  plus whatever you added in `install.conf`.
- Writes `/etc/fstab`, copies the Wi-Fi firmware into the new system, and sets NetworkManager to use iwd.

This is the long one: 5 to 20 minutes, depending on your internet.

### 04-configure.sh: settings and bootloader

Inside the new system (`arch-chroot`), it sets:
- time zone, clock, language, keyboard layout, computer name
- your user, with sudo rights, and the **passwords: you'll type these** (nothing shows while you type, which is normal)
- services: NetworkManager, iwd, t2fanrd (fans), fstrim (SSD), time sync
- zram compressed swap
- `apple-bce` in the initramfs, so the keyboard works even in an emergency shell
- the kernel parameters `intel_iommu=on iommu=pt pcie_ports=compat` (recommended by t2linux)
- **GRUB**, after checking `/boot/efi` is ARCHEFI:

```bash
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB --removable --no-nvram
grub-mkconfig -o /boot/grub/grub.cfg
```

`--removable` puts GRUB at `EFI/BOOT/BOOTX64.EFI`, which is where the Mac's boot picker looks.
`--no-nvram` leaves the Mac's boot settings alone, so **macOS stays the default**.

It also copies this guide to `~/arch-t2-macbook` in your new home folder.

## Reboot

```bash
umount -R /mnt
reboot
```

Pull out the USB stick when the screen goes black. Hold **Option** at power-on and choose **EFI Boot**.
Without Option, the Mac boots macOS as usual.

Next: [4. After installing](4-after-install.md)

---

<details><summary>Doing the whole install by hand (what the scripts run)</summary>

```bash
# partitions (in the free space only!)
sgdisk -n 0:0:+1G -t 0:ef00 -c 0:ARCHEFI /dev/nvme0n1
sgdisk -n 0:0:0   -t 0:8304 -c 0:ARCHROOT /dev/nvme0n1
partprobe /dev/nvme0n1; udevadm settle
mkfs.fat -F 32 -n ARCHEFI /dev/disk/by-partlabel/ARCHEFI
mkfs.ext4 -L archroot /dev/disk/by-partlabel/ARCHROOT
mount /dev/disk/by-partlabel/ARCHROOT /mnt
mount --mkdir /dev/disk/by-partlabel/ARCHEFI /mnt/boot/efi
findmnt /mnt/boot/efi                 # must NOT say nvme0n1p1

# repo + install
grep -q '^\[arch-mact2\]' /etc/pacman.conf || printf '\n[arch-mact2]\nServer = https://mirror.funami.tech/arch-mact2/os/x86_64\nSigLevel = Never\n' >> /etc/pacman.conf
pacstrap -K /mnt base linux-t2 linux-t2-headers linux-firmware intel-ucode apple-t2-audio-config \
  apple-bcm-firmware-fetcher t2fanrd arch-mact2-mirrorlist grub efibootmgr networkmanager iwd sudo nano
printf '\n[arch-mact2]\nInclude = /etc/pacman.d/arch-mact2-mirrorlist\nSigLevel = Never\n' >> /mnt/etc/pacman.conf
genfstab -U /mnt >> /mnt/etc/fstab
cp -n /usr/lib/firmware/brcm/*4364* /mnt/usr/lib/firmware/brcm/
mkdir -p /mnt/etc/NetworkManager/conf.d
printf '[device]\nwifi.backend=iwd\n' > /mnt/etc/NetworkManager/conf.d/wifi_backend.conf

# configure
arch-chroot /mnt
ln -sf /usr/share/zoneinfo/Region/City /etc/localtime; hwclock --systohc
nano /etc/locale.gen        # uncomment en_US.UTF-8 UTF-8 (and yours)
locale-gen; echo LANG=en_US.UTF-8 > /etc/locale.conf; echo KEYMAP=us > /etc/vconsole.conf
echo arch > /etc/hostname
passwd; useradd -m -G wheel USERNAME; passwd USERNAME
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
systemctl enable NetworkManager iwd t2fanrd
sed -i 's/^MODULES=()/MODULES=(apple-bce)/' /etc/mkinitcpio.conf; mkinitcpio -P
sed -i 's|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX="intel_iommu=on iommu=pt pcie_ports=compat"|' /etc/default/grub
findmnt /boot/efi           # must be ARCHEFI, NOT nvme0n1p1
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB --removable --no-nvram
grub-mkconfig -o /boot/grub/grub.cfg
exit
```
</details>
