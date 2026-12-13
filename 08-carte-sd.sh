#!/bin/sh
set -e

cd ~/socleSysteme
fdtoverlay -i linux-rpi/arch/arm64/boot/dts/broadcom/bcm2710-rpi-3-b.dtb \
    -o rpi3-qemu.dtb linux-rpi/arch/arm64/boot/dts/overlays/disable-bt.dtbo
rm -f carte-sd.img
truncate -s 256M carte-sd.img

/usr/sbin/sfdisk carte-sd.img <<EOF
label: dos
,64M,c
,128M,83
,,83
EOF

LOOP=$(sudo losetup --find --show --partscan carte-sd.img)

sudo mkfs.vfat -F 32 -n BOOT ${LOOP}p1
sudo mkfs.ext4 -q -L rootfs ${LOOP}p2
sudo mkfs.ext4 -q -L logs ${LOOP}p3

mkdir -p mnt-boot mnt-root
sudo mount ${LOOP}p1 mnt-boot
sudo mount ${LOOP}p2 mnt-root

sudo mkdir mnt-boot/overlays
sudo cp linux-rpi/arch/arm64/boot/dts/overlays/disable-bt.dtbo mnt-boot/overlays/
sudo cp linux-rpi/arch/arm64/boot/Image mnt-boot/kernel8.img
sudo cp linux-rpi/arch/arm64/boot/dts/broadcom/bcm2710-rpi-3-b.dtb mnt-boot/
sudo cp scripts/config.txt scripts/cmdline.txt mnt-boot/

sudo cp -a rootfs/. mnt-root/
sudo chown -R 0:0 mnt-root

sudo umount mnt-boot mnt-root
sudo losetup -d $LOOP
