# Overview

How the vendor AIC8800D80 driver is made to expose classic BR/EDR.

## Why changes are needed

The D80 is a dual-mode chip (`BTDM5.4`) whose mask ROM contains the
classic HCI stack, but its USB SKU is configured for LE-only:

| Symptom | Cause |
|---|---|
| classic HCI commands return `Unknown Command` | vendor BT patch installs a command-class filter |
| `Read Local Features` reports `BR/EDR Not Supported` (byte 4 bit 5) | controller feature report |
| `acl_mtu` stays 0, incoming connections get `-ECONNREFUSED` | kernel skips `Read Buffer Size` when BR/EDR is "unsupported" |
| `br/edr` missing from mgmt settings | same feature report |
| no classic HCI events | ROM suppresses them under the default event mask |

## Components

### 1. `aic_load_fw` — firmware gate (in memory)

`fw_patch_8800d80_u02.bin` is uploaded to BT core RAM at
`FW_RAM_PATCH_BASE_ADDR_8800D80_U02 = 0x0020B43C`. Two instructions in
it implement the classic-command gate:

| blob offset | stock | patched in memory |
|---|---|---|
| `0x0CB6` | `12 f0 91 0f` | `12 f0 00 0f` |
| `0x0D12` | `41 f2 05 03` | `4f f6 99 43` |

The driver verifies these bytes and rewrites them before the upload
(`aic_classic_patch_bt_blob()`). The file on disk remains stock.
Unknown layouts are left untouched and logged.

### 2. `aic_btusb` — feature fixup and bring-up

In the interrupt receive path, the driver rewrites the Read Local
Features command complete (`0x1003`) before the event reaches the HCI
core (`aic_classic_fixup_event()`):

- clears byte 4 bit 5 (`BR/EDR Not Supported`);
- sets byte 6 bit 0 (Extended Inquiry Response) and byte 6 bit 3
  (Simple Pairing).

The kernel then:

- reads the ACL buffer size during init (`acl_mtu = 1021`),
- grants `HCI_LM_ACCEPT` from `hci_proto_connect_ind()`,
- advertises `br/edr` in mgmt settings,
- enables SSP at init (`Write Simple Pairing Mode`), so pairing is
  authenticated Just Works instead of legacy PIN.

Without the SSP bit the kernel falls back to legacy PIN pairing; the
resulting unauthenticated link key is rejected by some peers (Android
returns `0x0E`, "Connection Rejected due to Security Reasons").

`hdev->setup` also sets the HCI event mask to all ones and runs a clean
page-scan cycle (scan off → page-scan activity `0x0012/0x0012` → scan
on), so classic events are delivered and the page-scan slot is valid.

### 3. Transport binding

The vendor `aic_btusb` must own the USB interface. Generic `btusb`
claims it by default, so it is blacklisted
(`config/blacklist-btusb.conf`).

## Connection flow

```
peer page
  -> controller answers (page scan slot 0)
  -> HCI Connection Request (0x04)
  -> kernel Accept Connection (0x0409)
  -> Connect Complete (0x03), L2CAP
  -> pairing / bonding / encryption
  -> classic profiles over ACL
```

## WiFi

WiFi runs from a separate firmware image (`fmacfw_8800d80_u02.bin`);
the BT patch blob is not used by the WiFi core. The board uses
`btmode 5` (shared antenna), so BT and WiFi share RF.
