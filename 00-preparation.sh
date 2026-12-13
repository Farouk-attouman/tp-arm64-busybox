#!/bin/sh
set -e

sudo apt update
sudo apt install -y build-essential bc bison flex libssl-dev libelf-dev cpio wget xz-utils git file qemu-system-arm qemu-user bzip2 dosfstools fdisk device-tree-compiler netcat-openbsd

mkdir -p ~/tp-arm64
cd ~/tp-arm64

wget https://toolchains.bootlin.com/downloads/releases/toolchains/aarch64/tarballs/aarch64--musl--stable-2025.08-1.tar.xz
tar xf aarch64--musl--stable-2026.08-1.tar.xz

echo 'export PATH=$HOME/tp-arm64/aarch64--musl--stable-2025.08-1/bin:$PATH' >> ~/.bashrc
