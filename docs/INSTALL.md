# Install

On the target board (root). The vendor DKMS driver is patched and
rebuilt; the kernel and the firmware file stay unchanged.

## Requirements

- AIC8800D80 USB radio (`a69c:8d81`).
- Vendor DKMS source at `/usr/src/aic8800-usb-*`.
- Kernel headers at `/lib/modules/$(uname -r)/build`.
- Module signing disabled or the modules signed for the kernel.
- No other Bluetooth adapter that relies on the generic `btusb`
  driver (it is blacklisted).

## Install

```sh
sudo scripts/install.sh
sudo reboot
```

`install.sh`:

- installs `config/blacklist-btusb.conf` as
  `/etc/modprobe.d/blacklist-btusb.conf` so `aic_btusb` owns the
  interface,
- applies `driver/patches` to the vendor DKMS source, builds the
  modules (`aic_load_fw`, `aic8800_fdrv`, `aic_btusb`) and installs
  them.

The vendor firmware file stays stock; the driver applies the classic
gate patch in memory at upload time and corrects the feature report on
the receive path.

## Verify

```sh
sudo scripts/verify.sh
```

Expected:

```
hci0 driver       aic_btusb
hciconfig hci0    UP RUNNING PSCAN ISCAN, ACL MTU 1021
features          00 00 00 00 40 00 09 00  (BR/EDR, EIR, SSP)
ssp               Read Simple Pairing Mode = 01
btmgmt -i 0 info  current settings include br/edr
dmesg             aic8800-classic: classic HCI gate disabled
```

## A2DP sink

BlueZ delays authorization of an incoming A2DP connection until it has
completed reverse service discovery. If that discovery never runs, the
L2CAP channel stays pending for 40 s and is then closed ("security
block"), even for a trusted device. With `ReverseServiceDiscovery`
enabled (the default), set:

```ini
# /etc/bluetooth/main.conf
[General]
ReverseServiceDiscovery = false
```

and restart `bluetooth`. The device must also be trusted
(`bluetoothctl trust <addr>`), otherwise BlueZ asks an agent to
authorize the service.

## Uninstall

```sh
sudo scripts/uninstall.sh
sudo reboot
```

Removes the `btusb` blacklist. The vendor DKMS source keeps the applied
patches; reinstall the DKMS package to revert them.
