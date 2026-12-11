#!/usr/bin/env bash
# Runs the four live-USB steps in order: Wi-Fi -> partitions -> install -> configure.
# Each step asks before doing anything destructive, and you can also run them
# one by one (scripts/live/01-wifi.sh, 02-partition.sh, ...).
set -euo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/../lib.sh"

require_live_usb
require_root

for s in 01-wifi.sh 02-partition.sh 03-install.sh 04-configure.sh; do
  printf '\n%s######## %s ########%s\n' "$BOLD" "$s" "$RESET"
  bash "$SCRIPT_DIR/$s" || die "$s stopped. Fix the problem above, then re-run: bash scripts/live/$s (and the steps after it)."
done
