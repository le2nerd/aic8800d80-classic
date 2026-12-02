#!/bin/bash
# Apply the aic8800-classic driver patches to the vendor DKMS source,
# build the modules from source and install them.
#
# Run as root on the target board, then reboot.
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }

SRC=$(ls -d /usr/src/aic8800-usb-* 2>/dev/null | sort -V | tail -1)
[ -n "$SRC" ] || { echo "aic8800 DKMS source not found under /usr/src"; exit 1; }
echo "== source: $SRC"

DRV="$SRC/USB/driver_fw/drivers"

apply() {
    local p="$1" f="$2" marker="$3"
    if grep -q "$marker" "$f"; then
        echo "== $(basename "$p"): already applied"
        return
    fi
    echo "== applying $(basename "$p")"
    ( cd "$DRV" && patch -p1 --forward < "$p" )
}

apply "$here/driver/patches/0001-aic8800-load-fw-patch-classic-gate-in-memory.patch" \
      "$DRV/aic8800/aic_load_fw/aicbluetooth.c" "aic_classic_patch_bt_blob"
apply "$here/driver/patches/0002-aic8800-btusb-classic-bringup.patch" \
      "$DRV/aic_btusb/aic_btusb.c" "aic_btusb_classic_setup"

echo "== build"
KDIR=/lib/modules/$(uname -r)/build
( cd "$DRV/aic8800"   && make -C "$KDIR" M="$PWD" modules 2>&1 | tail -3 )
( cd "$DRV/aic_btusb" && make -C "$KDIR" M="$PWD" modules 2>&1 | tail -3 )

K=/lib/modules/$(uname -r)/updates/dkms
install -d "$K"
cp -n "$K/aic_load_fw_usb.ko" "$K/aic_load_fw_usb.ko.pre-classic" 2>/dev/null || true
install -m 644 "$DRV/aic8800/aic_load_fw/aic_load_fw.ko"      "$K/aic_load_fw_usb.ko"
install -m 644 "$DRV/aic8800/aic8800_fdrv/aic8800_fdrv.ko"    "$K/aic8800_fdrv_usb.ko"
install -m 644 "$DRV/aic_btusb/aic_btusb.ko"                  "$K/aic_btusb_usb.ko"
depmod -a

echo
echo "Installed. Reboot to load the patched modules."
echo "Check with: dmesg | grep aic8800-classic"
