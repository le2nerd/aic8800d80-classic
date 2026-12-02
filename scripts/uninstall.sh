#!/bin/bash
# Remove the AIC8800D80 classic BR/EDR driver changes. Run as root, then
# reboot.
#
# The vendor DKMS source keeps the applied patches; reinstall the
# aic8800-usb package to revert those.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }

rm -f /etc/modprobe.d/blacklist-btusb.conf

echo "removed the btusb blacklist"
echo "NOTE: the vendor DKMS source still has the driver patches applied."
echo "      Reinstall the aic8800-usb package to revert them."
echo "Reboot to apply."
