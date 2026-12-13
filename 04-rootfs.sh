#!/bin/sh
set -e
umask 022
cd ~/socleSysteme
rm -rf rootfs
mkdir rootfs

cd busybox-1.38.0
make CROSS_COMPILE=aarch64-linux- CONFIG_PREFIX=$HOME/socleSysteme/rootfs install

cd ../rootfs
rm linuxrc
mkdir dev proc sys tmp etc root
mkdir -p var/www
mkdir -p var/log
cp ~/socleSysteme/scripts/init init
cp ~/socleSysteme/php-8.5.10/sapi/cgi/php-cgi usr/bin/php-cgi
chmod 755 usr/bin/php-cgi
chmod +x init
cp ~/socleSysteme/scripts/passwd etc/passwd
cp ~/socleSysteme/scripts/group etc/group
cp ~/socleSysteme/scripts/httpd.conf etc/httpd.conf
cp ~/socleSysteme/scripts/php.ini etc/php.ini
ln -s /tmp/resolv.conf etc/resolv.conf
cp ~/socleSysteme/scripts/index.php var/www/index.php
cp ~/socleSysteme/scripts/udhcpc.script etc/udhcpc.script
chmod 644 etc/passwd etc/group etc/httpd.conf etc/php.ini var/www/index.php
chmod 755 etc/udhcpc.script
