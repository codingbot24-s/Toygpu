
this project is just for learing how gpu and graphics driver works from user space graphics api to umd (usermode driver) and kmd(kernel mode driver) and my own emulated device in qemu that will send commands to actual host gpu this is just high level architecture


kernel is linux kernel
qemu is quick emu 
share is so i can see the locally builded kernel modules on guest via qemus 9p 
umd user mode driver
kmd kernel mode driver
buildroot provide us with filesystem and other utils

## Layout

| Folder | Tracked in git | Purpose |
|---|---|---|
| `qemu/` | no (ignored) | QEMU source and build tree; our virtual GPU device will be added here |
| `kernel/` | no (ignored) | Linux kernel source and build tree for the guest |
| `buildroot/` | no (ignored) | Buildroot, which builds the guest root filesystem (initramfs) |
| `rootfs-overlay/` | yes | Files copied into the guest rootfs (e.g. the 9p share mount script) |
| `kmd/` | yes | Kernel mode driver code (`kmd/hello/` is the test module) |
| `umd/` | yes | User mode driver and test apps |
| `patches/qemu/` | yes | Our QEMU changes as a patch series (see `docs/qemu-workflow.md`) |
| `scripts/` | yes | Helper scripts; `scripts/run-vm.sh` rebuilds and boots the VM |
| `build/` | no (contents ignored) | Build outputs |
| `docs/` | yes | Notes and documentation |
| `share/` | no (ignored) | Host folder shared into the guest at `/mnt/host` over 9p |

## Versions

| Component | Version | Notes |
|---|---|---|
| QEMU | 11.1.4 (stable) | `qemu/qemu-11.1.4`, built with `--target-list=x86_64-softmmu --enable-kvm --enable-gtk --enable-opengl --enable-virtfs` (debug build) |
| Guest Linux kernel | 7.3.8 | `kernel/linux-7.3.8` |
| Buildroot | 2026.11 | `buildroot/buildroot-2026.11` |
| Host GPU | see `docs/host-gpu.md` | AMD Renoir iGPU, RADV |
