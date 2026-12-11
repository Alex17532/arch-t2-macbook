#!/usr/bin/env bash
# After install, step 3: install paru, a helper for the AUR (Arch User Repository).
# Afterwards: paru -S PACKAGE   (and paru on its own updates everything, AUR included)
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_installed_arch
require_not_root
require_online

if command -v paru >/dev/null 2>&1; then
  ok "paru is already installed ($(paru --version | head -1))"
  exit 0
fi

step "Installing build tools"
sudo pacman -S --needed --noconfirm base-devel git

step "Building paru from the AUR"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
(cd "$tmp/paru-bin" && makepkg -si --noconfirm)

ok "paru installed. Try: paru -S visual-studio-code-bin"
info "AUR packages are made by users, not Arch. paru shows you the build script first: read it."
