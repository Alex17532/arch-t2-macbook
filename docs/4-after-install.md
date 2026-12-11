# 4. After installing

Boot Arch (hold **Option** at power-on, then choose **EFI Boot**) and log in with the username and
password you picked. It's a text login for now: the desktop comes in step 4.2.

## 4.1 First boot: get online and update

```bash
bash ~/arch-t2-macbook/scripts/post/01-first-boot.sh
```

It connects to Wi-Fi with NetworkManager (`nmcli`), updates everything (`pacman -Syu`), and checks
that the T2 kernel and fan control are running.

By hand: `nmtui` gives a simple text menu for Wi-Fi, then run `sudo pacman -Syu`.

## 4.2 Desktop

```bash
bash ~/arch-t2-macbook/scripts/post/02-desktop.sh
```

Choose **KDE Plasma** (recommended: very customisable, and it handles the Mac's high-DPI screen well) or
**GNOME**. The script also installs PipeWire sound, Bluetooth, fonts, Firefox and power profiles, then
enables the graphical login. Afterwards run `sudo reboot`.

> **High-DPI tip:** on a Retina screen, set scaling in System Settings → Display (KDE) or
> Settings → Displays (GNOME). 175-200% is usually right.

## 4.3 AUR helper (optional)

```bash
bash ~/arch-t2-macbook/scripts/post/03-aur-helper.sh
```

Installs [paru](https://github.com/Morganamilo/paru), so you can install community packages from the
AUR: `paru -S PACKAGE`. Running `paru` on its own updates everything.

## 4.4 T2 extras (menu)

```bash
bash ~/arch-t2-macbook/scripts/post/04-t2-extras.sh
```

| Option | What it does |
|---|---|
| Touch Bar | Installs `tiny-dfr`: function keys, plus media and brightness controls on the Touch Bar |
| Bluetooth | Installs and starts BlueZ |
| Wi-Fi keeps dropping | Adds `brcmfmac.feature_disable=0x82000` to the kernel parameters (backs up `/etc/default/grub` first) |
| Re-copy Wi-Fi firmware | Runs `apple-bcm-firmware-fetcher` again (e.g. after a macOS update) |
| Wi-Fi after sleep | Adds a sleep hook that reloads the Wi-Fi driver around suspend |
| Fans | Shows fan speeds and temperatures |
| Intel GPU | Explains how to switch to the Intel GPU for better battery life |

## 4.5 Health check

```bash
bash ~/arch-t2-macbook/scripts/post/05-health-check.sh
```

Read-only. It checks the kernel, EFI mount, firmware, Wi-Fi, fans and audio. Run `sudo bash ...` to also
check the bootloader file. Paste its output when asking for help.

## Day-to-day

| Task | Command |
|---|---|
| Update everything | `sudo pacman -Syu` (or `paru`) |
| Install a program | `sudo pacman -S NAME` (search: `pacman -Ss WORD`) |
| Remove a program | `sudo pacman -Rns NAME` |
| Flatpak apps (Spotify, etc.) | `sudo pacman -S flatpak`, then `flatpak install flathub com.spotify.Client` |
| Boot macOS | Restart and hold Option, or just restart: macOS is the default |
| Make Arch the default | In the Option boot picker, hold **Ctrl** and click EFI Boot |

**Never use `apt` or Ubuntu instructions.** This is Arch: use `pacman`, `paru` or Flatpak.
The [Arch Wiki](https://wiki.archlinux.org) is the best Linux documentation there is, for any distro.

**Kernel updates:** the T2 kernel (`linux-t2`) updates through `pacman -Syu` from the `arch-mact2` repo.
Don't install the plain `linux` kernel as your only kernel: it has no T2 drivers, so your keyboard won't work.
