# aic8800d80-classic

Classic **BR/EDR** support for the **AIC8800D80** USB radio
(`a69c:8d81`), which ships in an LE-only configuration.

Everything is contained in the **vendor AIC DKMS driver**. No kernel
patches and no modified firmware file.

Tested platform:

- Sipeed Longan Pi 3H (Allwinner H618), Armbian
- kernel `6.18.65-current-sunxi64` (stock kernel modules)
- AIC8800 USB DKMS driver `5.0+git20260123.5f7be68d`

## What it does

The controller is dual-mode but reports LE-only. The driver changes
make it behave as a BR/EDR capable controller:

- lifts the vendor BT patch's classic-HCI command-class gate,
- corrects the false `BR/EDR Not Supported` LMP feature report, so the
  kernel reads the ACL buffer size, accepts incoming connections and
  advertises `br/edr`,
- sets the HCI event mask and page-scan configuration needed for
  inbound classic connections,
- advertises EIR and Simple Pairing, so pairing is authenticated
  Just Works instead of legacy PIN.

HFP/HSP is not supported by the hardware (SCO MTU `0:0`).

## How it works

1. **`aic_load_fw` — firmware gate**
   The vendor BT patch blob (`fw_patch_8800d80_u02.bin`, uploaded to BT
   core RAM at `0x0020B43C`) contains two instructions that reject
   classic HCI command classes. The driver patches them **in memory**
   at upload time, after verifying the blob layout. The file on disk
   stays stock.

2. **`aic_btusb` — feature fixup**
   The controller reports `BR/EDR Not Supported` in its Read Local
   Features command complete. The transport driver clears that bit on
   the receive path, so the HCI core treats the device as dual-mode.

   The driver also sets the HCI event mask and runs the page-scan
   configuration in `hdev->setup`.

3. **Transport binding**
   The vendor `aic_btusb` driver must own the interface. Generic
   `btusb` is blacklisted so it does not claim it.

Exact patch contents, offsets and hashes: [`docs/PATCHES.md`](docs/PATCHES.md).
Architecture: [`docs/OVERVIEW.md`](docs/OVERVIEW.md).

## Requirements

- AIC8800D80 USB radio (`a69c:8d81`) and a kernel for the board.
- The vendor `aic8800-usb` DKMS source under `/usr/src/aic8800-usb-*`.
- Kernel headers for the running kernel.
- Root access.

## Install

```sh
sudo scripts/install.sh
sudo reboot
sudo scripts/verify.sh
```

`install.sh` is idempotent. It:

- blacklists `btusb` so `aic_btusb` binds,
- applies `driver/patches` to the vendor DKMS source, builds the
  modules and installs them.

Expected after reboot:

```
hci0 driver       aic_btusb
hciconfig hci0    UP RUNNING PSCAN ISCAN, ACL MTU 1021
btmgmt -i 0 info  current settings include br/edr
dmesg             aic8800-classic: classic HCI gate disabled
```

Adapter visibility and pairing policy (name, class, discoverable,
pairable) are configured in BlueZ as usual; they are outside this
driver.

## Limitations

- HFP/HSP unavailable (SCO MTU `0:0`).
- The firmware patch verifies the exact blob version and refuses
  unknown layouts (safe, but a new `fw_patch` file needs updated
  offsets).
- Blacklisting `btusb` affects all Bluetooth transports on the host;
  on systems with other Bluetooth adapters use a targeted udev
  unbind/bind rule instead.
- Module signing must be disabled or the modules signed for the target.

## Uninstall

```sh
sudo scripts/uninstall.sh
sudo reboot
```

## Credits

This project patches the **AICSemi aic8800 Wi-Fi/Bluetooth driver**
(`Copyright (C) AICSemi 2018-2020`), as packaged by **Radxa Computer
Co., Ltd** for Debian/Armbian:

| | |
|---|---|
| Source package | `aic8800` (binaries: `aic8800-usb-dkms`, `aic8800-firmware`) |
| Maintainer | Radxa Computer Co., Ltd `<dev@radxa.com>` |
| Packaged version | `5.0+git20260123.5f7be68d-11` |
| Packaging repository | https://github.com/radxa-pkg/aic8800 |

The driver sources under `src/*` are licensed **GPL-2** per the
package's `/usr/share/doc/aic8800-usb-dkms/copyright` (some files state
"version 2 or any later version"). The packaging repository metadata
lists GPL-3.0; these patches only touch the GPL-2 driver sources.


## License

GPL-2.0-only. See [`LICENSE`](LICENSE). The driver patches apply to the
vendor GPL-2.0 sources.
