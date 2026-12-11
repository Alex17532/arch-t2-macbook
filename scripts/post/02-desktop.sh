#!/usr/bin/env bash
# After install, step 2: install a desktop (KDE Plasma or GNOME), sound,
# Bluetooth, fonts and a browser.
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_installed_arch
require_not_root
require_online

COMMON=(
  pipewire pipewire-pulse pipewire-alsa wireplumber     # sound
  bluez bluez-utils                                     # Bluetooth
  noto-fonts noto-fonts-emoji ttf-dejavu ttf-liberation # fonts
  firefox xdg-user-dirs xdg-utils power-profiles-daemon brightnessctl
)
KDE=(plasma-meta sddm konsole dolphin kate ark spectacle gwenview okular kcalc)
GNOME=(gnome gnome-tweaks gdm)

step "Which desktop?"
info "1) KDE Plasma  - looks like Windows/macOS hybrid, very customisable (recommended)"
info "2) GNOME       - clean and simple, macOS-like workflow"
ask choice "Choose 1 or 2" "1"
case "$choice" in
  1) DE=("${KDE[@]}"); DM=sddm; NAME="KDE Plasma" ;;
  2) DE=("${GNOME[@]}"); DM=gdm; NAME="GNOME" ;;
  *) die "Please choose 1 or 2." ;;
esac

step "Installing $NAME (a few minutes)"
sudo pacman -S --needed --noconfirm "${COMMON[@]}" "${DE[@]}"

step "Enabling services"
sudo systemctl enable "$DM" bluetooth power-profiles-daemon
xdg-user-dirs-update || true
ok "$NAME installed. Login screen: $DM"

cat <<EOF

    Reboot to get the graphical login:  sudo reboot
    Wi-Fi: use the network icon in the panel (your network is already saved).
    Keyboard backlight and screen brightness keys work in the desktop.
EOF
