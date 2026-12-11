#!/usr/bin/env bash
# After install, step 4: optional T2 Mac extras and fixes, from a menu.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_installed_arch
require_not_root

touchbar() {
  require_online
  step "Touch Bar (tiny-dfr)"
  sudo pacman -S --needed --noconfirm tiny-dfr
  sudo systemctl enable --now tiny-dfr 2>/dev/null || true
  if [ ! -f /etc/tiny-dfr/config.toml ] && [ -f /usr/share/tiny-dfr/config.toml ]; then
    sudo mkdir -p /etc/tiny-dfr
    sudo cp /usr/share/tiny-dfr/config.toml /etc/tiny-dfr/config.toml
  fi
  ok "Installed. Reboot if the Touch Bar stays dark."
  info "Settings (e.g. show F1-F12 by default): sudo nano /etc/tiny-dfr/config.toml"
}

bluetooth() {
  require_online
  step "Bluetooth"
  sudo pacman -S --needed --noconfirm bluez bluez-utils
  sudo systemctl enable --now bluetooth
  ok "Bluetooth on. Pair from the desktop's Bluetooth settings, or with: bluetoothctl"
}

wifi_drops() {
  step "Fix Wi-Fi that connects and then keeps dropping"
  local p='brcmfmac.feature_disable=0x82000'
  if grep -q "$p" /etc/default/grub; then ok "Already applied"; return; fi
  sudo cp /etc/default/grub "/etc/default/grub.bak.$(date +%F)"
  sudo sed -i -E "s|^(GRUB_CMDLINE_LINUX=\")(.*)\"|\1\2 $p\"|; s|=\" |=\"|" /etc/default/grub
  grep '^GRUB_CMDLINE_LINUX=' /etc/default/grub | sed 's/^/    /'
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  ok "Applied. Reboot to use it. (Backup of the old file: /etc/default/grub.bak.$(date +%F))"
}

refetch_firmware() {
  step "Re-copy Wi-Fi/Bluetooth firmware from the macOS partition"
  sudo apple-bcm-firmware-fetcher
  sudo modprobe -r brcmfmac_wcc 2>/dev/null || true
  sudo modprobe -r brcmfmac 2>/dev/null || true
  sudo modprobe brcmfmac
  ok "Done. If Wi-Fi is still missing, reboot."
}

sleep_hook() {
  step "Wi-Fi after sleep: unload the Wi-Fi driver before suspend, reload it after"
  warn "Suspend on T2 Macs depends on your kernel version and may still be unreliable."
  warn "This hook only helps with Wi-Fi being dead after waking."
  sudo tee /usr/lib/systemd/system-sleep/t2-wifi >/dev/null <<'EOF'
#!/bin/sh
# Reload Broadcom Wi-Fi around suspend (installed by arch-t2-macbook)
case "$1" in
  pre)  modprobe -r brcmfmac_wcc 2>/dev/null; modprobe -r brcmfmac ;;
  post) modprobe brcmfmac ;;
esac
EOF
  sudo chmod 755 /usr/lib/systemd/system-sleep/t2-wifi
  ok "Installed /usr/lib/systemd/system-sleep/t2-wifi (delete that file to undo)"
}

fans() {
  step "Fans and temperatures"
  systemctl --no-pager status t2fanrd 2>/dev/null | head -3 || true
  find /sys/devices -path '*APP0001*' -name 'fan*_input' 2>/dev/null | while read -r f; do
    printf '    %s: %s RPM\n' "$(basename "$f" _input)" "$(cat "$f")"
  done
  command -v sensors >/dev/null 2>&1 || sudo pacman -S --needed --noconfirm lm_sensors
  sensors 2>/dev/null | grep -E 'Package|Core 0|edge' || true
  info "Fan curve settings (file appears after t2fanrd first runs): sudo nano /etc/t2fand.conf, then  sudo systemctl restart t2fanrd"
}

graphics_info() {
  step "Using the Intel GPU instead of the AMD one"
  cat <<'EOF'
    Linux uses the AMD GPU by default on 15/16-inch models, which runs hotter and
    uses more battery. Switching to the Intel GPU needs a firmware trick
    (apple_set_os) plus a gmux setting. Doing only half of it can leave you with
    a black screen, so it is not automated here. Follow the t2linux guide step
    by step:

      https://wiki.t2linux.org/guides/hybrid-graphics/
EOF
}

while :; do
  step "T2 extras: choose an option"
  info "1) Touch Bar support (tiny-dfr)"
  info "2) Bluetooth"
  info "3) Fix Wi-Fi that keeps disconnecting (kernel parameter)"
  info "4) Re-copy Wi-Fi firmware from macOS"
  info "5) Wi-Fi after sleep fix"
  info "6) Show fan speeds and temperatures"
  info "7) Intel GPU / battery life (info)"
  info "q) Quit"
  ask opt "Option" "q"
  case "$opt" in
    1) touchbar ;;
    2) bluetooth ;;
    3) wifi_drops ;;
    4) refetch_firmware ;;
    5) sleep_hook ;;
    6) fans ;;
    7) graphics_info ;;
    q|Q) exit 0 ;;
    *) warn "Unknown option '$opt'" ;;
  esac
done
