#!/bin/sh
set -e

cd ~/socleSysteme
if [ ! -d busybox-1.38.0 ]; then
    wget https://busybox.net/downloads/busybox-1.38.0.tar.bz2
    tar xf busybox-1.38.0.tar.bz2
fi
cd busybox-1.38.0

make defconfig
sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
make CROSS_COMPILE=aarch64-linux- -j4
