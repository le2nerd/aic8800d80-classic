#!/bin/bash
# Install the AIC8800D80 classic BR/EDR driver changes.
#
# Patches and rebuilds the vendor AIC8800 DKMS driver; the kernel and the
# firmware file are left unchanged.
#
# Run as root on the target board, then reboot.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }

echo "== 1/2 blacklist btusb (aic_btusb must own the interface) =="
install -m 0644 "$here/config/blacklist-btusb.conf" /etc/modprobe.d/blacklist-btusb.conf

echo "== 2/2 driver patches + build =="
"$here/scripts/install-driver.sh"

echo
echo "Done. Reboot to load the patched modules."
echo "After reboot run scripts/verify.sh"
