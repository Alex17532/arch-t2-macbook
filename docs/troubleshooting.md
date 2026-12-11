# Troubleshooting

Run the health check first: `bash ~/arch-t2-macbook/scripts/post/05-health-check.sh`

## Booting

### "Software update is required" when choosing EFI Boot
Secure Boot is still on. See [step 1.2](1-prepare-macos.md#12-turn-off-secure-boot-by-hand-once).

### No "EFI Boot" option in the Option picker after installing
GRUB wasn't installed to ARCHEFI. Boot the USB, then:

```bash
mount /dev/disk/by-partlabel/ARCHROOT /mnt          # btrfs: add  -o subvol=@
mount /dev/disk/by-partlabel/ARCHEFI /mnt/boot/efi
findmnt /mnt/boot/efi                               # must NOT be nvme0n1p1
arch-chroot /mnt
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB --removable --no-nvram
grub-mkconfig -o /boot/grub/grub.cfg
exit; umount -R /mnt; reboot
```

### The Mac boots into something broken or a black screen
Hold **Option** at power-on and choose macOS. If the picker itself misbehaves, reset NVRAM: hold
**Option+Cmd+P+R** at power-on until it chimes or the logo appears twice. Because this guide never
writes to NVRAM or the Mac's EFI partition, macOS is always still bootable.

### Keyboard and trackpad don't work after booting
A kernel without T2 support booted. In GRUB choose **Advanced options → linux-t2**. `uname -r` should contain `t2`.
If you installed the plain `linux` package, remove it: `sudo pacman -Rns linux`.

### Dropped to an emergency shell
Usually a wrong `/etc/fstab`. Boot the USB, mount as above, check `cat /mnt/etc/fstab` against `blkid`.
Regenerate it with `genfstab -U /mnt > /mnt/etc/fstab`.

## Wi-Fi

### Wi-Fi not detected (no wlan0)
```bash
sudo journalctl -k --grep=brcmfmac
```
`error -2` or `Direct firmware load ... failed` means the firmware files are missing. Fix:
```bash
sudo apple-bcm-firmware-fetcher                 # copies it from the macOS partition
# or, from the backup you made in macOS:
sudo tar -xC /usr/lib/firmware/brcm -f /path/to/firmware.tar
sudo modprobe -r brcmfmac_wcc; sudo modprobe -r brcmfmac; sudo modprobe brcmfmac
```
Check: `ls /usr/lib/firmware/brcm | grep -i apple` should list files.

If you can't get online at all: use **USB tethering** from a phone, or regenerate `firmware.tar` in macOS.

### "No station on device wlan0" (iwctl)
iwd started before the Wi-Fi card appeared: `systemctl restart iwd` (add `sudo` on the installed system).

### Wi-Fi connects, then keeps dropping
- Make sure NetworkManager uses iwd: `cat /etc/NetworkManager/conf.d/wifi_backend.conf` should show `wifi.backend=iwd`.
  wpa_supplicant 2.11 has a known bug with these Broadcom chips.
- Add the kernel parameter `brcmfmac.feature_disable=0x82000`: option 3 in `scripts/post/04-t2-extras.sh`.

### Wi-Fi dead after sleep
Option 5 in `scripts/post/04-t2-extras.sh`, or reload by hand:
`sudo modprobe -r brcmfmac_wcc; sudo modprobe -r brcmfmac; sudo modprobe brcmfmac`

## Hardware

### Fans are very loud (or never spin)
`systemctl status t2fanrd` should say active. If not: `sudo systemctl enable --now t2fanrd`.
Fan curves live in `/etc/t2fand.conf` (created the first time t2fanrd runs).

### Runs hot, poor battery (15"/16" models)
Linux uses the AMD GPU by default. See the [t2linux hybrid graphics guide](https://wiki.t2linux.org/guides/hybrid-graphics/)
to use the Intel GPU instead. `sudo pacman -S power-profiles-daemon` (installed by the desktop script)
adds power-saver mode to the battery menu.

### No sound
- `pacman -Q apple-t2-audio-config` should be installed. Reboot after installing it.
- In the sound settings, pick the "Speakers" or "Headphones" profile of the Apple Audio Device.
- `systemctl --user status pipewire wireplumber` should both be running.

### Touch Bar blank
Install `tiny-dfr` (option 1 in the extras script) and reboot.

### Suspend doesn't work or doesn't wake
Suspend is the weakest part of Linux on T2 Macs, and it depends on the model and kernel version.
Try the latest `linux-t2` (`sudo pacman -Syu`), the Wi-Fi sleep hook, and the
[t2linux wiki](https://wiki.t2linux.org/). As a workaround, turn off automatic sleep in power settings.

### Screen too small or too big
Set display scaling in the desktop's settings (175-200% on Retina). For the text console: `setfont ter-132b`.

## Packages

### "invalid or corrupted package (PGP signature)"
Update the keyring first: `sudo pacman -Sy archlinux-keyring && sudo pacman -Syu`

### "target not found: linux-t2"
The `arch-mact2` repo isn't enabled. Check `grep -A2 arch-mact2 /etc/pacman.conf`, and add it back:
```bash
printf '\n[arch-mact2]\nInclude = /etc/pacman.d/arch-mact2-mirrorlist\nSigLevel = Never\n' | sudo tee -a /etc/pacman.conf
sudo pacman -Sy
```

## Still stuck?
- [t2linux wiki](https://wiki.t2linux.org/) and its Discord/Matrix (linked on the wiki)
- [Arch Wiki](https://wiki.archlinux.org/)
- Open an issue on this repo with the output of `05-health-check.sh`
