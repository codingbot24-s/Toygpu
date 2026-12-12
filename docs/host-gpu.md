# Host GPU

The GPU on the host that our QEMU device will render with (Option B: guest commands → QEMU device → host Vulkan → this GPU).

Recorded 2026-12-12 with `vulkaninfo --summary`.

| Item | Value |
|---|---|
| GPU device name | AMD Radeon Graphics (RADV RENOIR), PCI vendor `0x1002`, device `0x1638` |
| Vulkan driver | RADV (`DRIVER_ID_MESA_RADV`), AMD's hardware Vulkan driver in Mesa, driver version 26.3.2 |
| Vulkan API version | 1.4.363 (conformance 1.4.5.3) |
| Device type | Integrated GPU (`PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU`) |
| Host kernel | 7.3.8-1-cachyos |
| Mesa version | 26.3.2 (packages `mesa` and `vulkan-radeon` 3:26.3.2-1, `vulkan-icd-loader` 1.4.363.0) |

## Checks

- Only one Vulkan physical device is listed, and it is the RADV hardware driver. No software device (llvmpipe/lavapipe) is present.
- `vkcube` (Wayland) selects GPU 0, the RADV Renoir iGPU, and renders 120 frames with no errors.
