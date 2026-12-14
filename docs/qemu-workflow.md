# QEMU workflow: keeping our device in git

`qemu/` is ignored by this repo, but our device code lives inside the QEMU
source tree. We keep our changes as a **patch series** in `patches/qemu/`,
and `scripts/qemu-patches.sh` moves them between the QEMU tree and the repo.

## How it works

The QEMU tree `qemu/qemu-11.1.4/` is its own small git repo:

```
upstream-11.1.4 (tag)   unmodified QEMU 11.1.4 release tarball
  └─ commit             our change 1   ─┐
  └─ commit             our change 2    ├─ exported as patches/qemu/0001-…, 0002-…
  └─ ...                               ─┘
```

- The QEMU repo is **local only**. It's never pushed anywhere.
- `patches/qemu/*.patch` is what's tracked in this repo and pushed to GitHub.

## Everyday loop: changing the device

1. Edit files in `qemu/qemu-11.1.4/` (for example `hw/misc/toygpu.c`).
2. Build and test: `scripts/run-vm.sh`.
3. Commit the change **in the QEMU tree**, with a QEMU-style subject:
   ```
   cd qemu/qemu-11.1.4
   git add -A
   git commit -m "hw/misc/toygpu: <what changed>"
   ```
   To fix up the last commit instead of adding a new one, use `git commit --amend`.
4. Export the series into this repo and commit it here:
   ```
   cd ../..
   scripts/qemu-patches.sh export
   git add patches/qemu
   git commit -m "qemu: <what changed>"
   ```

`export` refuses to run while the QEMU tree has uncommitted changes, so a
half-finished edit never ends up in a patch. It rewrites `patches/qemu/`
from scratch every time, so the folder always matches the QEMU tree's
commits exactly.

## Rebuilding from a fresh QEMU

On a new machine, or to start over:

```
mkdir -p qemu && cd qemu
curl -O https://download.qemu.org/qemu-11.1.4.tar.xz
curl -O https://download.qemu.org/qemu-11.1.4.tar.xz.sig
gpg --verify qemu-11.1.4.tar.xz.sig qemu-11.1.4.tar.xz   # signed by Michael Roth, QEMU release signer
tar xf qemu-11.1.4.tar.xz
cd ..
scripts/qemu-patches.sh apply qemu/qemu-11.1.4
```

`apply` creates the baseline commit and the `upstream-11.1.4` tag, then
applies every patch in order with `git am`. It refuses to run on a tree that
already has our commits.

Then configure and build:

```
mkdir qemu/qemu-11.1.4/build && cd qemu/qemu-11.1.4/build
../configure --target-list=x86_64-softmmu --enable-kvm --enable-gtk --enable-opengl --enable-virtfs
make -j"$(nproc)" qemu-system-x86_64
```

## Verified

On 2026-12-14 a fresh extract of the QEMU 11.1.4 tarball, run through
`apply`, produced a `hw/misc/toygpu.c` identical to the one in the working
tree, and `qemu-system-x86_64` built successfully.
