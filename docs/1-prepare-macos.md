# 1. Prepare macOS

Everything here happens in macOS. Nothing on the disk changes until step 1.4, and that step only shrinks
macOS with Apple's own tool. Your files stay where they are.

Open **Terminal** (Cmd+Space, type "Terminal"), then get this guide:

```bash
cd ~/Downloads
curl -L https://github.com/Alex17532/arch-t2-macbook/archive/refs/heads/main.tar.gz | tar xz
cd arch-t2-macbook-main
```

## 1.1 Check your Mac

```bash
bash scripts/macos/01-preflight.sh
```

This is read-only. It checks that the Mac is Intel with a T2 chip, shows the disk layout, warns about
Boot Camp or leftover Linux partitions, and lists what you need.

**Before going further, back up your Mac** (Time Machine is fine).

## 1.2 Turn off Secure Boot (by hand, once)

Apple only lets you change this from Recovery, so it can't be scripted:

1. Shut down. Power on **holding Cmd+R** until the Apple logo appears.
2. Choose your user and enter its password.
3. In the menu bar: **Utilities → Startup Security Utility**. Enter the password again.
4. **Secure Boot → No Security**.
5. **Allowed Boot Media → Allow booting from external or removable media**.
6. Apple menu → Restart.

Skip this and the Mac shows "Software update is required" when you try to boot the USB.

> **Why "No Security"?** Linux isn't signed by Apple. This only affects which operating systems the
> T2 chip allows to boot. FileVault, your password and macOS's other protections stay as they are.

## 1.3 Back up the Wi-Fi firmware

```bash
bash scripts/macos/02-backup-wifi-firmware.sh
```

Apple's Wi-Fi and Bluetooth chips need firmware files that only come with macOS. The installer USB
usually copies them by itself, but if it doesn't, this backup is how you get online.

The script:
1. Installs the Xcode Command Line Tools if missing (the t2linux script needs Python 3). If a window
   pops up, click Install, wait, then run the script again.
2. Downloads and runs the official [t2linux firmware script](https://wiki.t2linux.org/tools/firmware.sh).
3. Checks that the archive `~/Downloads/firmware.tar` has correctly named files (`brcmfmac4364b2-pcie.apple,...`).
4. Optionally copies `firmware.tar` **and this whole guide** onto a second USB stick. Do that if you
   can. It makes the install much easier.

<details><summary>Doing it by hand</summary>

```bash
xcode-select --install
curl -sL https://wiki.t2linux.org/tools/firmware.sh | bash -s create_archive
tar -tf ~/Downloads/firmware.tar | head
```
Good: names like `brcmfmac4364b2-pcie.apple,kauai.bin`. Bad: `C-4364__s-B2/...` or `.trx` files,
which means Python was missing.
</details>

## 1.4 Make space for Linux

```bash
bash scripts/macos/03-shrink-macos.sh
```

It reads how much space macOS uses, suggests a size (used space + 30 GB), checks your choice is safe
(at least used + 20 GB for macOS, and at least 20 GB freed for Linux), asks you to type `SHRINK`, then runs:

```bash
sudo diskutil apfs resizeContainer disk0s2 <size>g
```

The Mac may look frozen for a minute. Don't interrupt it. Afterwards `diskutil list internal` shows a
`(free space)` line. Leave it empty: the Linux installer partitions it.

**How much for Linux?** 40 GB is enough to try it out, 80 GB or more for daily use.

> **Don't use Disk Utility's Partition button.** On T2 Macs it often fails halfway ("disk could not be
> found"). The Terminal command is reliable.

> **Boot Camp users:** Windows' partition is left alone. Never resize it.

Next: [2. Make the installer USB](2-make-usb.md)
