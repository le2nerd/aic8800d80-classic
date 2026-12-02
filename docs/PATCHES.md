# Patch inventory

Exact changes, offsets and hashes. All changes are in the vendor
`aic8800-usb` DKMS source; the kernel and the firmware file are
unmodified.

Tested against: `aic8800-usb 5.0+git20260123.5f7be68d-11`,
kernel `6.18.65-current-sunxi64`.

## Driver patches

`driver/patches/0001-aic8800-load-fw-patch-classic-gate-in-memory.patch`

- `aic8800/aic_load_fw/aicbluetooth.c`: verify and rewrite the BT patch
  blob in memory before upload
- new module parameter `enable_classic` (default `1`)

`driver/patches/0002-aic8800-btusb-classic-bringup.patch`

- `aic_btusb/aic_btusb.c`:
  - `aic_classic_fixup_event()`: rewrite the Read Local Features
    (`0x1003`) command complete on the receive path:
    - clear byte 4 bit 5 (`BR/EDR Not Supported`)
    - set byte 6 bit 0 (Extended Inquiry Response)
    - set byte 6 bit 3 (Simple Pairing)
  - `enable_classic` parameter and `hdev->setup`: HCI event mask all
    ones, clean page-scan cycle

## Vendor BT patch blob

`/lib/firmware/aic8800_fw/USB/aic8800D80/fw_patch_8800d80_u02.bin`
is uploaded to BT core RAM at `0x0020B43C`
(`FW_RAM_PATCH_BASE_ADDR_8800D80_U02`). Two instructions implement the
classic HCI command-class gate:

| blob offset | stock | patched in memory |
|---|---|---|
| `0x0CB6` | `12 f0 91 0f` | `12 f0 00 0f` |
| `0x0D12` | `41 f2 05 03` | `4f f6 99 43` |

The file on disk remains stock:
SHA-256 `f0e2f5bbc17bc327ca7f1574ff55370dfd863d931514347bb4abc18a74f6218f`.

## Feature fixup

Read Local Features command complete layout:

```
[0] 0x0E event
[1] plen
[2] ncmd
[3] opcode low   (0x03)
[4] opcode high  (0x10)
[5] status
[6..13] features
```

The driver rewrites the feature bytes before passing the event to the
HCI core:

| byte | bit | meaning | action |
|---|---|---|---|
| `features[4]` (`p[8]`) | 5 | `BR/EDR Not Supported` | clear |
| `features[6]` (`p[10]`) | 0 | Extended Inquiry Response | set |
| `features[6]` (`p[10]`) | 3 | Simple Pairing | set |

Expected reply after the fix: `05 03 10 00 00 00 00 00 40 00 09 00`.

Setting the Simple Pairing bit makes the kernel send
`Write Simple Pairing Mode` at init; pairing is then authenticated
Just Works. Without it the kernel uses legacy PIN pairing, and peers
may reject the resulting unauthenticated link key (`0x0E`,
"Connection Rejected due to Security Reasons").

## HCI bring-up

`hdev->setup` in `aic_btusb`:

- `Set Event Mask 0x0C01` = 8 x `0xff` (stored by the ROM at
  `0x203F24`; the ROM suppresses classic events under the default mask)
- clean page-scan cycle: `Write Scan Enable 0x00`, `Write Page Scan
  Activity 0x0012/0x0012`, `Write Scan Enable 0x03` (frees a stale
  page-scan context at `0x202044`, allocates it on slot 0)

## Transport binding

`config/blacklist-btusb.conf` → `/etc/modprobe.d/`, `blacklist btusb`
so `aic_btusb` owns the interface.

## Loader

Stock loader, `btmode 5` (`BT_ONLY_COANT`). No loader change is
required.
