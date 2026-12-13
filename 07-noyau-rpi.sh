#!/bin/sh
set -e

cd ~/socleSysteme
if [ ! -d linux-rpi ]; then
    git clone --depth=1 --branch rpi-6.18.y https://github.com/raspberrypi/linux linux-rpi
fi
cd linux-rpi

make ARCH=arm64 CROSS_COMPILE=aarch64-linux- bcm2711_defconfig
./scripts/config --enable USB_DWCOTG --enable USB_USBNET --enable USB_NET_SMSC95XX \
    --enable USB_NET_CDCETHER --enable USB_NET_RNDIS_HOST
make ARCH=arm64 CROSS_COMPILE=aarch64-linux- olddefconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux- -j4 Image dtbs
