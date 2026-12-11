# FAQ

**Is my Mac supported?**
Intel Macs with a T2 chip: MacBook Pro 2018-2020, MacBook Air 2018-2020, Mac mini 2018, iMac Pro,
iMac 2020 and Mac Pro 2019. `scripts/macos/01-preflight.sh` checks for you. Apple Silicon (M1 and later) is not
supported: look at [Asahi Linux](https://asahilinux.org) instead. Macs without a T2 can use the normal Arch installer.

**Will this delete macOS or my files?**
No. macOS is shrunk, not erased, and Linux goes into the freed space. A backup is still strongly
recommended, because any disk change can go wrong (a power cut, for example).

**What about Boot Camp / Windows?**
It stays. You get a triple boot: macOS, Windows and Linux, all in the Option boot picker. Never resize the
Boot Camp partition, and never install a bootloader to `nvme0n1p1` (Windows Boot Manager lives there).

**How do I choose which OS starts?**
Hold **Option** at power-on. macOS stays the default. To make Linux the default, hold **Ctrl** while
clicking **EFI Boot** in the picker.

**Why a separate EFI partition instead of the Mac's?**
The Mac's EFI partition is small and holds Apple's and Windows' boot files. Damaging it can make the
Mac unbootable until you do Internet Recovery. A separate 1 GB partition costs nothing and removes that risk.

**Why `SigLevel = Never` for the arch-mact2 repo?**
That's how the t2linux project publishes it: the packages aren't signed. Packages from the official Arch repos are still
verified as usual. If that bothers you, you can build `linux-t2` yourself from the t2linux sources.

**Can I encrypt the disk?**
Yes, with LUKS, but these scripts don't do it, to keep things simple. The early `apple-bce` module the scripts
add means the built-in keyboard works at the password prompt. See the Arch Wiki's
[dm-crypt](https://wiki.archlinux.org/title/Dm-crypt/Encrypting_an_entire_system) page.

**ext4 or btrfs?**
ext4 (the default) is simple and robust. btrfs adds compression and snapshots (e.g. with `snapper` or `timeshift`)
so you can roll back a bad update. Set `ROOT_FS="btrfs"` in `install.conf`.

**Is there an easier way?**
[CachyOS](https://cachyos.org), an Arch-based distribution, has a graphical installer with T2 support
([its guide](https://wiki.cachyos.org/installation/installation_t2macbook/)). The macOS-side preparation in this
guide (Secure Boot, firmware, shrinking macOS) is the same. This guide is for people who want plain Arch and
want to understand each step.

**Can I update macOS afterwards?**
Yes. macOS updates don't touch the Linux partitions. After a big macOS update you might run
`sudo apple-bcm-firmware-fetcher` in Linux to pick up newer Wi-Fi firmware (optional).
