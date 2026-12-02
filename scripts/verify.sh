#!/bin/bash
# Verify the AIC8800D80 classic BR/EDR driver changes.
# Run as root on the target board (read-only checks).
set -u

echo "== transport driver =="
readlink -f /sys/class/bluetooth/hci0/device/driver 2>/dev/null || echo "hci0 missing"

echo "== adapter =="
hciconfig -a hci0 2>&1 | grep -E "UP RUNNING|BD Addr|Name:|Class|MTU|Features"

echo "== raw Read Local Features (driver fixup applied) =="
hcitool -i hci0 cmd 0x04 0x0003 2>&1 | tail -1

echo "== SSP mode (enabled by the feature fixup) =="
hcitool -i hci0 cmd 0x03 0x0055 2>&1 | tail -1

echo "== mgmt settings =="
btmgmt -i 0 info 2>/dev/null | grep -E "current settings"

echo "== scan state =="
hcitool -i hci0 cmd 0x03 0x0019 2>&1 | tail -1
hcitool -i hci0 cmd 0x03 0x001b 2>&1 | tail -1

echo "== page-scan context (0x202044) =="
hcitool -i hci0 cmd 0x3f 0x0001 44 20 20 00 20 04 2>&1 | tail -2

echo "== dmesg =="
if dmesg | grep -qiE "oops|undefined instruction"; then
    echo "FAIL: kernel oops present"
else
    echo "OK: no oops"
fi
dmesg | grep -iE "aic8800-classic" | head -2

echo "== expected =="
cat <<'EOF'
driver : aic_btusb
adapter: UP RUNNING PSCAN ISCAN, ACL MTU 1021
features: 00 00 00 00 40 00 09 00  (BR/EDR, EIR, SSP)
ssp    : Read Simple Pairing Mode = 01
mgmt   : current settings include br/edr
scan   : Write Scan Enable = 0x03
dmesg  : aic8800-classic: classic HCI gate disabled
EOF
