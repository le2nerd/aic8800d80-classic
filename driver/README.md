# Driver patches (vendor DKMS: aic8800-usb)

Two patches applied to the vendor DKMS source. Together they provide
classic BR/EDR without modifying the firmware file or the kernel.

Tested against: `aic8800-usb 5.0+git20260123.5f7be68d-11`
(kernel `6.18.65-current-sunxi64`).

## 0001 — lift the classic HCI gate in memory

File: `USB/driver_fw/drivers/aic8800/aic_load_fw/aicbluetooth.c`

The loader uploads `fw_patch_8800d80_u02.bin` to BT core RAM at
`0x0020B43C`. The vendor patch contains a command-class filter that
rejects classic HCI commands. The patch rewrites two instructions in
the in-memory copy, after verifying the blob layout:

- `0x0CB6`: `tst r2,#0x91` -> `tst r2,#0x00`
- `0x0D12`: `movw r3,#0x1005` -> the classic buffer-size fixup

New module parameter: `enable_classic` (default `1`).
Unknown blob versions are left untouched and logged.

Result: the firmware file on disk stays stock
(SHA-256 `f0e2f5bb…f6218f`).

## 0002 — classic bring-up in the BT transport

File: `USB/driver_fw/drivers/aic_btusb/aic_btusb.c`

Adds:

1. `aic_classic_fixup_event()` — on the interrupt receive path, correct
   the Read Local Features (`0x1003`) command complete:
   - clear `BR/EDR Not Supported` (byte 4 bit 5);
   - set `Extended Inquiry Response` (byte 6 bit 0) and
     `Simple Pairing` (byte 6 bit 3).

   The HCI core then reads the ACL buffer size, accepts inbound
   connections, advertises `br/edr`, and enables SSP at init instead of
   falling back to legacy PIN pairing.
2. `enable_classic` parameter and an `hdev->setup` callback that sets
   the HCI event mask to all ones and runs the clean page-scan cycle
   (scan off, page-scan activity `0x0012/0x0012`, scan on).

## Binding requirement

The vendor `aic_btusb` must own the USB interface. Generic `btusb`
claims it by default; `config/blacklist-btusb.conf` blacklists `btusb`.

## Applying

The DKMS source lives at `/usr/src/aic8800-usb-<version>/`. The paths in
the patches are relative to `USB/driver_fw/drivers/`:

```sh
cd /usr/src/aic8800-usb-<version>/USB/driver_fw/drivers
patch -p1 < .../0001-...patch
patch -p1 < .../0002-...patch
```

### Building (important: DKMS caches a copy)

`dkms` builds from `/var/lib/dkms/.../<version>/build`, which is a
**copy** made when the package was added, not the live `/usr/src`
tree. Updating `/usr/src` alone is not enough. Either

- remove the stale build dir first, or
- build manually (see `../scripts/install-driver.sh`):

```sh
make -C /lib/modules/$(uname -r)/build M=$PWD/aic8800 modules
make -C /lib/modules/$(uname -r)/build M=$PWD/aic_btusb modules
install -m644 aic8800/aic_load_fw/aic_load_fw.ko    /lib/modules/$(uname -r)/updates/dkms/aic_load_fw_usb.ko
install -m644 aic8800/aic8800_fdrv/aic8800_fdrv.ko  /lib/modules/$(uname -r)/updates/dkms/aic8800_fdrv_usb.ko
install -m644 aic_btusb/aic_btusb.ko                /lib/modules/$(uname -r)/updates/dkms/aic_btusb_usb.ko
depmod -a && reboot
```

`../scripts/install-driver.sh` automates exactly this.

## Result

With the **stock** `fw_patch_8800d80_u02.bin` on disk and these patches:

```
dmesg:   aic8800-classic: classic HCI gate disabled
disk:    f0e2f5bb…f6218f (stock)
hci0:    aic_btusb, UP RUNNING PSCAN ISCAN, ACL MTU 1021
features: 00 00 00 00 40 00 09 00   (BR/EDR, EIR, SSP)
HCI:     Write Scan Enable -> Success
SSP:     Simple Pairing Mode enabled at init
```

and a peer can pair (SSP Just Works, no PIN) and use classic profiles.
