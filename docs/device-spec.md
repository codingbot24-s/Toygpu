# Toy GPU: Hardware Specification

**Interface version: 0.1** (Phase 1, identification and register access only)

## Hardware specs

This document defines the guest-visible hardware interface. The QEMU device
must expose the values below, and the Linux kernel driver must use them to
identify the device. If code and this document disagree, the code is wrong.

In version 0.1 the device has no display, no command processing, no DMA and
no interrupts. Later versions add these and bump the interface version (see
[Versioning](#versioning)).

### Conventions

- Register offsets are in bytes from the start of BAR0, written in hex (`0x0c`).
- Bit ranges are written `[high:low]`, inclusive. Bit 0 is the least significant bit.
- **RO** = read-only, **RW** = read/write, **WO** = write-only.
- "Reserved" bits read as 0. Software must write 0 to them, and the device ignores their written value.
- All multibyte values are **little-endian**.

## PCI identity

Offsets are byte offsets in the PCI Type 0 configuration header. Multibyte
fields are little-endian.

This is how our device appears to the guest and the kernel driver:

| Field | Offset | Width | Value |
| --- | --- | --- | --- |
| Vendor ID | `0x00` | 16 bits | `0x1234` |
| Device ID | `0x02` | 16 bits | `0x7a67` |
| Revision ID | `0x08` | 8 bits | `0x01` |
| Class code | `0x09` | 24 bits | `0x030200` |
| Header type | `0x0e` | 8 bits | `0x00` (normal device, single function) |
| Subsystem vendor ID | `0x2c` | 16 bits | `0x1234` |
| Subsystem ID | `0x2e` | 16 bits | `0x0001` |
| Interrupt pin | `0x3d` | 8 bits | `0x00` (none; no interrupts in v0.1) |

The revision ID says which hardware version this is. It changes when the
hardware itself changes. The *interface* version is in the `VERSION`
register.

The class code `0x030200` means base class `0x03` (display controller),
subclass `0x02` (3D controller), programming interface `0x00`. It is
deliberately not `0x030000` (VGA-compatible), so the guest doesn't treat
the device as a legacy VGA device and no generic VGA or framebuffer driver
binds to it.

The device has no PCI capabilities list in v0.1. MSI arrives in a later
version.

### Why these IDs are safe

Vendor ID `0x1234` isn't assigned to any real company by the PCI-SIG. QEMU
has long used it for its own emulated and experimental devices (`1234:1111`
is the standard VGA/bochs display, `1234:11e8` is the `edu` teaching
device). Device ID `0x7a67` isn't used by any QEMU device, so no in-tree
Linux driver binds to `1234:7a67`, and the guest will never confuse this
device with real hardware.

An earlier draft used `1af4:10f0`. That was rejected: `0x1af4` is Red Hat's
real vendor ID, its `0x1000`–`0x10ff` device range is reserved for virtio,
and Linux's `virtio_pci` driver matches every `0x1af4` device.

These IDs are **only for private VMs**. The device must never be
distributed as real hardware under them.

## BAR0: GPU control registers

BAR0 is at offset `0x10` in PCI configuration space. Firmware or the OS
assigns its base address. GPU register offsets are measured in bytes from
that base address. BAR1–BAR5 are not implemented and read as 0.

| Property | Requirement |
| --- | --- |
| Region size | 256 bytes (`0x100`), covering offsets `0x00` through `0xff` |
| Type | 32-bit, non-prefetchable memory-mapped I/O (MMIO) |
| Byte order | Little-endian (least significant byte at the lowest address) |
| Access width | 32-bit reads and writes only, aligned to 4-byte boundaries |

The Linux driver must use `readl()` and `writel()` on the mapped region.
QEMU must reject unaligned accesses and accesses of any other width, as
described in [Error behaviour](#error-behaviour). The last aligned 4-byte
access starts at offset `0xfc`.

**Implementation requirement:** the device model must see each guest
access with its **original size and offset**, so that it can detect and
report bad widths and unaligned accesses itself. The bus must not silently
split, widen or drop accesses before they reach the device.

## Register map

| Offset | Name | Width | Access | Reset value | Description |
| --- | --- | --- | --- | --- | --- |
| `0x00` | `MAGIC` | 32 bits | RO | `0x55504754` | Fixed identification constant. Its bytes in memory are ASCII `T` `G` `P` `U`. The driver must check this before using the device. |
| `0x04` | `VERSION` | 32 bits | RO | `0x00000001` | Interface version, see [VERSION](#version-0x04-ro) |
| `0x08` | `CAPS` | 32 bits | RO | `0x00000000` | Feature bitfield, see [CAPS](#caps-0x08-ro) |
| `0x0c` | `STATUS` | 32 bits | RO | `0x00000001` | Device status bitfield, see [STATUS](#status-0x0c-ro) |
| `0x10` | `ERROR_INFO` | 32 bits | RO | `0x00000000` | Details of the first recorded access error, see [ERROR_INFO](#error_info-0x10-ro) |
| `0x14` | `ERROR_CLEAR` | 32 bits | WO | n/a (no stored state) | Clears error state, see [ERROR_CLEAR](#error_clear-0x14-wo) |
| `0x18` | `SCRATCH` | 32 bits | RW | `0x00000000` | Free test register, see [SCRATCH](#scratch-0x18-rw) |
| `0x1c`–`0xff` | reserved | n/a | n/a | n/a | Not mapped, see [Error behaviour](#error-behaviour) |

No two registers overlap. Each register occupies exactly 4 bytes starting
at its offset.

### `VERSION` (0x04, RO)

| Bits | Field | Value (v0.1) | Meaning |
| --- | --- | --- | --- |
| `[31:16]` | `MAJOR` | `0x0000` | Incompatible interface changes bump this |
| `[15:0]` | `MINOR` | `0x0001` | Backward-compatible additions bump this |

Packed value: `VERSION = (MAJOR << 16) | MINOR`.

**Driver rule:** a driver written for version `M.n` must refuse to bind if
the device's `MAJOR != M`. It may bind if `MAJOR == M` and the device's
`MINOR >= n`.

### `CAPS` (0x08, RO)

| Bits | Field | Value (v0.1) | Meaning |
| --- | --- | --- | --- |
| `[31:0]` | reserved | `0` | No optional features exist in v0.1 |

Later versions assign bits here (planned: display/scanout, command ring,
fence interrupts, 3D rendering). Until a bit is defined in this table it is
reserved and reads 0. A driver must ignore bits it doesn't know.

### `STATUS` (0x0c, RO)

| Bits | Field | Reset | Meaning |
| --- | --- | --- | --- |
| `[0]` | `READY` | `1` | 1 = the device has finished reset and its registers can be used. In v0.1 this is always 1 whenever software can observe it. |
| `[1]` | `ERROR` | `0` | 1 = at least one access error has occurred since the last clear. Sticky: stays set until cleared through `ERROR_CLEAR`. |
| `[2]` | `ERROR_OVERFLOW` | `0` | 1 = another access error happened while `ERROR` was already set. That error's details were **not** recorded. Sticky: cleared together with `ERROR`. |
| `[31:3]` | reserved | `0` | Read as 0 |

### `ERROR_INFO` (0x10, RO)

Holds the details of the **first** access error since the last clear.
Later errors don't overwrite it. They only set `STATUS.ERROR_OVERFLOW`.

| Bits | Field | Meaning |
| --- | --- | --- |
| `[7:0]` | `CODE` | Error code (table below). `0` = no error recorded |
| `[11:8]` | `SIZE` | Access size in bytes (1, 2, 4 or 8) |
| `[19:12]` | `OFFSET` | BAR0 offset of the access (8 bits cover the whole 256-byte BAR) |
| `[30:20]` | reserved | Read as 0 |
| `[31]` | `IS_WRITE` | 1 = the faulting access was a write, 0 = a read |

Reset value is `0x00000000` (no error recorded).

**Error codes:**

| Code | Name | Cause |
| --- | --- | --- |
| `0x00` | `NONE` | No error recorded |
| `0x01` | `WRITE_RO` | Write to a read-only register |
| `0x02` | `READ_WO` | Read from a write-only register |
| `0x03` | `BAD_WIDTH` | Access size other than 4 bytes |
| `0x04` | `UNALIGNED` | 4-byte access whose offset isn't a multiple of 4 |
| `0x05` | `UNMAPPED` | Access to a reserved offset (`0x1c`–`0xff`) |

If an access breaks more than one rule, only one code is recorded. The
checks run in this order, and the first failing check wins: `BAD_WIDTH`,
`UNALIGNED`, `UNMAPPED`, then `WRITE_RO` / `READ_WO`.

### `ERROR_CLEAR` (0x14, WO)

| Bits | Field | Meaning |
| --- | --- | --- |
| `[0]` | `CLEAR` | Writing 1 clears `STATUS.ERROR` and `STATUS.ERROR_OVERFLOW`, and sets `ERROR_INFO` to 0. Writing 0 does nothing. |
| `[31:1]` | reserved | Ignored |

A valid write to `ERROR_CLEAR` is not itself an error. Reading
`ERROR_CLEAR` is a `READ_WO` error.

### `SCRATCH` (0x18, RW)

All 32 bits are read/write with no side effects. A read returns exactly
the last value written, or `0x00000000` after reset. Software uses it to
check that MMIO writes and reads reach the device.

## Error behaviour

The device never ignores a bad access silently. Every error below:

1. has the guest-visible effect listed in the table,
2. is recorded in `STATUS` and `ERROR_INFO` (see [ERROR_INFO](#error_info-0x10-ro)), and
3. is logged by QEMU as a **guest error** (visible when QEMU runs with
   guest-error logging enabled), including the access type, offset, size
   and, for writes, the value.

| Case | Read result | Write effect | Error code |
| --- | --- | --- | --- |
| Write to a read-only register (`MAGIC`, `VERSION`, `CAPS`, `STATUS`, `ERROR_INFO`) | n/a | Ignored; the register keeps its value | `WRITE_RO` |
| Read from a write-only register (`ERROR_CLEAR`) | `0xffffffff` | n/a | `READ_WO` |
| Access size other than 4 bytes (1, 2 or 8 bytes) | All ones for the access size (`0xff`, `0xffff` or `0xffffffffffffffff`) | Ignored | `BAD_WIDTH` |
| 4-byte access at an offset not divisible by 4 | `0xffffffff` | Ignored | `UNALIGNED` |
| Access to a reserved offset (`0x1c`–`0xff`) | `0xffffffff` | Ignored | `UNMAPPED` |

Failed reads return all ones because that's also what a PCI read returns
when no device answers. A driver that reads `0xffffffff` from `MAGIC` must
treat the device as missing or broken.

The device has no internal errors of its own in v0.1. Every error comes
from a guest access.

## Reset behaviour

A **device reset** happens on:

- VM power-on,
- VM reset (for example `system_reset` in the QEMU monitor, or a guest reboot), and
- a PCI function-level reset of this device, if the guest kernel requests one.

On a device reset, every BAR0 register returns to its reset value:

| Register | After reset |
| --- | --- |
| `MAGIC` | `0x55504754` (constant, never changes) |
| `VERSION` | `0x00000001` (constant, never changes) |
| `CAPS` | `0x00000000` (constant, never changes) |
| `STATUS` | `0x00000001` (`READY` = 1, `ERROR` = 0, `ERROR_OVERFLOW` = 0) |
| `ERROR_INFO` | `0x00000000` |
| `ERROR_CLEAR` | No state to reset |
| `SCRATCH` | `0x00000000` |

The PCI configuration space is reset by the standard PCI rules: the command
register is cleared (memory decoding off), so the guest must re-enable
memory decoding before it accesses BAR0 again.

Reset is immediate. `STATUS.READY` is already 1 by the time software can
access BAR0 after a reset.

## Versioning

- This document describes interface **0.1** (`VERSION = 0x00000001`).
- Adding registers in reserved space or assigning `CAPS` bits is a **minor** bump.
- Changing or removing the meaning, offset or width of an existing register is a **major** bump.
- Every version gets a row in the changelog below.

## Changelog

| Version | Changes |
| --- | --- |
| 0.1 | Initial version: PCI identity `1234:7a67`, 256-byte BAR0, `MAGIC`, `VERSION`, `CAPS`, `STATUS`, `ERROR_INFO`, `ERROR_CLEAR`, `SCRATCH`; error and reset behaviour |
