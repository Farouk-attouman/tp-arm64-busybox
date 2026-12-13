#!/bin/sh
set -e

cd ~/socleSysteme
wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.34.tar.xz
tar xf linux-6.18.34.tar.xz
cd linux-6.18.34

make ARCH=arm64 CROSS_COMPILE=aarch64-linux- defconfig
./scripts/config --enable VIRTIO_MMIO --enable VIRTIO_NET
make ARCH=arm64 CROSS_COMPILE=aarch64-linux- olddefconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux- -j$(nproc) Image
