# 2. Make the installer USB

You need a USB stick of 2 GB or more. **Everything on it is erased.**

```bash
bash scripts/macos/04-make-usb.sh
```

The script:
1. Finds the latest release of [t2linux/archiso-t2](https://github.com/t2linux/archiso-t2/releases/latest).
   It's the official Arch installer plus the T2 kernel, so the keyboard, trackpad and Wi-Fi work in it.
2. Downloads it to `~/Downloads`. It resumes if interrupted, and checks the SHA-256 if the release has one.
3. Lists your **external** disks and asks which one is the stick.
4. Refuses `disk0` (the internal SSD) and anything that isn't an external physical disk.
5. Asks you to type `ERASE`, then writes the image with `dd`. Press **Ctrl+T** to see progress.

Already have the ISO? Pass its path: `bash scripts/macos/04-make-usb.sh ~/Downloads/archlinux-t2-....iso`

If macOS then says "The disk you inserted was not readable", click **Ignore**. That's expected.

<details><summary>Doing it by hand</summary>

```bash
diskutil list external              # find the stick, e.g. disk4: check the size!
sudo diskutil unmountDisk /dev/disk4
sudo dd if=~/Downloads/FILE.iso of=/dev/rdisk4 bs=1m
```
Or use a graphical tool: [balenaEtcher](https://etcher.balena.io/) or [USBImager](https://bztsrc.gitlab.io/usbimager/).
</details>

## Booting it

1. Plug in the stick (and the second stick with the firmware, if you have one) and **shut down**.
2. Power on **holding Option (alt)** until the boot picker appears.
3. Choose the orange **EFI Boot** icon. If there are two, try the right-hand one first.
4. Press Enter on the default Arch entry.

You'll land at a `root@archiso ~ #` prompt. The keyboard and trackpad should work.
If you see **"Software update is required"**, Secure Boot is still on: redo step 1.2.

Next: [3. Install Arch](3-install.md)
