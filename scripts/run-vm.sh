#!/usr/bin/env bash
set -euo pipefail

project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
qemu_build="$project/qemu/qemu-11.2.0-rc3/build"
kernel="$project/kernel/linux-7.3.8"
buildroot="$project/buildroot/buildroot-2026.11"
rootfs="$buildroot/output/images/rootfs.cpio"
share="$project/share"
overlay="$project/rootfs-overlay"
mount_script=etc/init.d/S30hostshare
jobs=${JOBS:-$(nproc)}

if [[ ! -f "$qemu_build/Makefile" || ! -f "$kernel/.config" || ! -f "$buildroot/.config" ]]; then
    printf 'Place this script in toy-gpu alongside the configured qemu/, kernel/, and buildroot/ directories.\n' >&2
    exit 1
fi

if [[ ! -x "$overlay/$mount_script" ]]; then
    printf 'Install the executable guest startup script at %s.\n' "$overlay/$mount_script" >&2
    exit 1
fi

# Let Ninja and Kbuild track their own source and header dependencies.
make -C "$qemu_build" -j"$jobs" qemu-system-x86_64
make -C "$kernel" -j"$jobs" bzImage modules

# Buildroot regenerates its CPIO on make, so skip the invocation when its
# configuration and overlay are already in the existing image.
rootfs_changed=
if [[ -f "$rootfs" ]]; then
    rootfs_changed=$(find "$buildroot" \
        \( -path "$buildroot/output" -o -path "$buildroot/dl" -o -name .git \) -prune -o \
        -type f -newer "$rootfs" -print -quit)
fi
if [[ ! -f "$rootfs" || -n "$rootfs_changed" || "$overlay/$mount_script" -nt "$rootfs" ]] ||
   ! cmp -s "$overlay/$mount_script" "$buildroot/output/target/$mount_script"; then
    make -C "$buildroot" BR2_ROOTFS_OVERLAY="$overlay"
    test -f "$rootfs"
    cmp "$overlay/$mount_script" "$buildroot/output/target/$mount_script"
else
    printf 'Buildroot initramfs is up to date.\n'
fi

mkdir -p -- "$share"
exec "$qemu_build/qemu-system-x86_64" \
    -accel kvm \
    -m 512M \
    -kernel "$kernel/arch/x86/boot/bzImage" \
    -initrd "$rootfs" \
    -append 'console=ttyS0' \
    -device virtio-vga \
    -virtfs "local,path=$share,mount_tag=hostshare,security_model=mapped-xattr" \
    -nographic
