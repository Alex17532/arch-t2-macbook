# Arch Linux on a T2 MacBook

> **This is the scripted companion to the guide at [mrkvch.net/guide](https://mrkvch.net/guide).**
> The website walks through every step by hand. This repo follows the same steps and adds scripts that
> run each one, with safety checks built in. Read the guide to understand the process, and use the
> scripts to do it with less typing and fewer chances to make a mistake. You can switch between them at any step.

Step-by-step instructions, with scripts for nearly every step, for installing **Arch Linux alongside macOS**
on Intel Macs with the **Apple T2 chip** (most Intel Macs from 2018 to 2020: MacBook Pro, MacBook Air,
Mac mini, iMac Pro). macOS stays installed and works exactly as before. If you have Boot Camp Windows,
that stays too.

It's written for people who have **never installed Arch before**. Every step says what it does and why,
and the scripts check for the dangerous mistakes so you can't make them.

> Written on a 2019 15" MacBook Pro (MacBookPro15,1). Other T2 models use the same process, though
> details like the Wi-Fi chip name differ. Run `scripts/macos/01-preflight.sh` to check your Mac.

---

## Why T2 Macs need a special guide

The normal Arch installer **won't work** on these Macs:

| Problem | Fix used in this guide |
|---|---|
| Keyboard, trackpad, Touch Bar, speakers and fans are behind the T2 chip | The `linux-t2` kernel and the `arch-mact2` repo from the [t2linux](https://t2linux.org) project |
| Wi-Fi/Bluetooth firmware is Apple's and only ships with macOS | It's copied from macOS (automatically, with a backup copy you make first) |
| Secure Boot blocks Linux | One setting in macOS Recovery |
| The Mac's EFI partition is fragile, and breaking it means Internet Recovery | Linux gets **its own** EFI partition, and the scripts refuse to touch the Mac's |
| wpa_supplicant Wi-Fi is buggy with this chip | iwd is used instead |

## The golden rules

The scripts enforce all of these. If you type commands yourself, follow them too:

1. **Never format, mount or install a bootloader to `nvme0n1p1`.** It's the Mac's own EFI partition
   (and Boot Camp's Windows Boot Manager lives there).
2. **Never create a new partition table** on `nvme0n1`. No "wipe disk", no `sgdisk -o`, no `--zap-all`.
3. **Only shrink macOS from macOS** (`diskutil apfs resizeContainer`). Linux tools can't safely resize APFS.
4. **Never resize the Boot Camp partition.**
5. **Back up your Mac first.**

---

## Overview (1-2 hours)

| # | Where | What | Script | Guide |
|---|---|---|---|---|
| 1 | macOS | Check your Mac, turn off Secure Boot | `scripts/macos/01-preflight.sh` | [docs/1-prepare-macos.md](docs/1-prepare-macos.md) |
| 2 | macOS | Back up the Wi-Fi firmware | `scripts/macos/02-backup-wifi-firmware.sh` | 〃 |
| 3 | macOS | Shrink macOS to free up space | `scripts/macos/03-shrink-macos.sh` | 〃 |
| 4 | macOS | Download the installer and write it to USB | `scripts/macos/04-make-usb.sh` | [docs/2-make-usb.md](docs/2-make-usb.md) |
| 5 | Live USB | Wi-Fi, partitions, install, bootloader | `scripts/live/install-all.sh` | [docs/3-install.md](docs/3-install.md) |
| 6 | Arch | Update, desktop, Touch Bar, extras | `scripts/post/01-first-boot.sh` ... | [docs/4-after-install.md](docs/4-after-install.md) |

Something wrong? See [docs/troubleshooting.md](docs/troubleshooting.md). Want it gone? See [docs/uninstall.md](docs/uninstall.md).
More questions: [docs/faq.md](docs/faq.md).

## Quick start

**In macOS** (Terminal app):

```bash
cd ~/Downloads
curl -L https://github.com/Alex17532/arch-t2-macbook/archive/refs/heads/main.tar.gz | tar xz
cd arch-t2-macbook-main
bash scripts/macos/01-preflight.sh
```

Then do the Recovery step it prints (turn Secure Boot off), and run:

```bash
bash scripts/macos/02-backup-wifi-firmware.sh
bash scripts/macos/03-shrink-macos.sh
bash scripts/macos/04-make-usb.sh
```

**Boot the USB:** shut down, hold **Option (alt)** while powering on, and choose **EFI Boot**.

**On the live USB** (`root@archiso` prompt). If you copied this guide to a second USB stick in step 2:

```bash
mkdir /tmp/usb && mount /dev/sdb1 /tmp/usb      # lsblk shows the right name
cp -r /tmp/usb/arch-t2-macbook /root/ && cp /tmp/usb/firmware.tar /tmp/ ; umount /tmp/usb
cd /root/arch-t2-macbook
bash scripts/live/install-all.sh
```

Without a second stick, connect to Wi-Fi by hand first (see [docs/3-install.md](docs/3-install.md#option-b-no-second-stick)), then:

```bash
curl -L https://github.com/Alex17532/arch-t2-macbook/archive/refs/heads/main.tar.gz | tar xz
cd arch-t2-macbook-main
bash scripts/live/install-all.sh
```

**After rebooting into Arch** (hold Option, choose EFI Boot, and log in):

```bash
bash ~/arch-t2-macbook/scripts/post/01-first-boot.sh
bash ~/arch-t2-macbook/scripts/post/02-desktop.sh
```

## What you end up with

- Arch Linux with the `linux-t2` kernel, on its own partitions (ext4 by default, btrfs optional)
- GRUB on a separate 1 GB Linux EFI partition. The Mac's boot settings are not changed:
  macOS still boots by default, and holding Option shows Linux
- Working keyboard, trackpad, Wi-Fi (NetworkManager + iwd), sound, fan control (t2fanrd),
  and optionally the Touch Bar (tiny-dfr) and Bluetooth
- KDE Plasma or GNOME (your choice), PipeWire audio, zram swap
- The `arch-mact2` repo enabled, so T2 kernel updates arrive with normal `pacman -Syu`

### What works

| Feature | Status |
|---|---|
| Keyboard, trackpad, keyboard backlight | Works |
| Wi-Fi, Bluetooth | Works (needs the firmware from macOS, which is handled) |
| Speakers, headphone jack, microphone | Works (`apple-t2-audio-config`) |
| Fans | Works (`t2fanrd`) |
| Touch Bar | Works (`tiny-dfr`, optional step) |
| Display brightness, external displays over USB-C | Works |
| Suspend / sleep | Unreliable on many models. See the troubleshooting guide |
| Touch ID, the T2 camera on some models | Not supported |
| Intel GPU only (better battery on 15"/16") | Possible, but manual: [t2linux hybrid graphics guide](https://wiki.t2linux.org/guides/hybrid-graphics/) |

## Repository layout

```
scripts/
  lib.sh                      shared helpers (also runs on macOS's old bash 3.2)
  macos/                      run in macOS Terminal
    01-preflight.sh           read-only checks
    02-backup-wifi-firmware.sh
    03-shrink-macos.sh
    04-make-usb.sh
  live/                       run on the installer USB, as root
    install.conf              your settings: username, time zone, language...
    install-all.sh            runs 01-04 in order
    01-wifi.sh  02-partition.sh  03-install.sh  04-configure.sh
    chroot-setup.sh           used by 04 inside the new system
  post/                       run on your new Arch install, as your user
    01-first-boot.sh  02-desktop.sh  03-aur-helper.sh  04-t2-extras.sh  05-health-check.sh
docs/                         the step-by-step guide
```

All scripts are plain bash and commented. Read them before running them: that's good practice with
any script from the internet, and it's how you learn what Arch is doing.

## Credits

- **[mrkvch.net/guide](https://mrkvch.net/guide)**: the companion website guide, by the same author as this repo

It also builds on other people's work:

- **[t2linux](https://t2linux.org)**: the T2 kernel patches, [archiso-t2](https://github.com/t2linux/archiso-t2),
  the firmware script, `apple-bcm-firmware-fetcher`, `t2fanrd`, `tiny-dfr`, the `arch-mact2` repo and the
  [wiki](https://wiki.t2linux.org/), without which none of this would work
- **[The Arch Wiki](https://wiki.archlinux.org/title/Installation_guide)**

## License

[MIT](LICENSE). No warranty: you're changing partitions on your own computer. Back up first.
