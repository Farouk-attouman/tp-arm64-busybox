#!/bin/sh
set -e

cd ~/socleSysteme/rootfs
find . | cpio -o -H newc --owner=0:0 | gzip > ../initramfs.cpio.gz
