#!/usr/bin/env bash
# After install, step 1: get online, update, and check the T2 bits work.
# Run as your normal user:  bash ~/arch-t2-macbook/scripts/post/01-first-boot.sh
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_installed_arch
require_not_root

online() { curl -fsS --max-time 5 -o /dev/null https://archlinux.org 2>/dev/null; }

step "Internet"
if online; then
  ok "Online"
else
  systemctl is-active -q NetworkManager || sudo systemctl enable --now NetworkManager
  sleep 3
  nmcli radio wifi on || true
  nmcli device wifi rescan 2>/dev/null || true
  sleep 3
  nmcli device wifi list || true
  ask ssid "Wi-Fi network name" ""
  [ -n "$ssid" ] || die "No network given."
  nmcli --ask device wifi connect "$ssid" || die "Couldn't connect. Try the text menu: nmtui"
  for _ in $(seq 1 15); do online && break; sleep 2; done
  online || die "Connected to Wi-Fi but no internet. See docs/troubleshooting.md."
  ok "Online (NetworkManager remembers this network)"
fi

step "Updating the system"
sudo pacman -Syu --noconfirm
ok "Up to date"

step "Quick T2 check"
case "$(uname -r)" in
  *t2*) ok "Running the T2 kernel ($(uname -r))" ;;
  *) warn "Kernel $(uname -r) has no 't2' in its name: keyboard/trackpad may not work. Pick the linux-t2 entry in GRUB." ;;
esac
systemctl is-active -q t2fanrd && ok "Fan control running" || warn "t2fanrd is not running: sudo systemctl enable --now t2fanrd"
if [ -e /sys/class/net/wlan0 ] || ls -d /sys/class/net/*/wireless >/dev/null 2>&1; then ok "Wi-Fi hardware detected"; fi

cat <<'EOF'

    Next, pick what you want:
      bash ~/arch-t2-macbook/scripts/post/02-desktop.sh      # KDE Plasma or GNOME desktop
      bash ~/arch-t2-macbook/scripts/post/03-aur-helper.sh   # paru, for AUR packages
      bash ~/arch-t2-macbook/scripts/post/04-t2-extras.sh    # Touch Bar, Bluetooth, fixes
      bash ~/arch-t2-macbook/scripts/post/05-health-check.sh # check everything works
EOF
