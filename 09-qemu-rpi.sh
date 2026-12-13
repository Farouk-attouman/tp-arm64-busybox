#!/bin/sh

cd ~/socleSysteme
qemu-system-aarch64 -M raspi3b -nographic \
    -kernel linux-rpi/arch/arm64/boot/Image \
    -dtb rpi3-qemu.dtb \
    -drive file=carte-sd.img,if=sd,format=raw \
    -netdev user,id=net0,hostfwd=tcp::8080-:80 \
    -device usb-net,netdev=net0 \
    -append "earlycon=pl011,mmio32,0x3f201000 console=ttyAMA0,115200 root=/dev/mmcblk0p2 rootfstype=ext4 rootwait init=/init" \
    | tee demarrage-pi.log
