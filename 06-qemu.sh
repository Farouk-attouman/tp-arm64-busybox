#!/bin/sh

cd ~/socleSysteme
qemu-system-aarch64 -M virt -cpu cortex-a57 -m 512M -nographic \
    -kernel linux-6.18.34/arch/arm64/boot/Image \
    -initrd initramfs.cpio.gz \
    -netdev user,id=net0,hostfwd=tcp::8080-:80 \
    -device virtio-net-device,netdev=net0 \
    -append "console=ttyAMA0"
