#!/bin/sh
set -e

cd ~/socleSysteme
if [ ! -d php-8.5.10 ]; then
    wget https://www.php.net/distributions/php-8.5.10.tar.xz
    tar xf php-8.5.10.tar.xz
fi
cd php-8.5.10

./configure --host=aarch64-linux --prefix=/usr --with-config-file-path=/etc \
    --disable-all --disable-cli --enable-cgi \
    --disable-opcache-jit --without-pcre-jit \
    CFLAGS="-O2 -D_LARGEFILE64_SOURCE"

make -j4 EXTRA_LDFLAGS_PROGRAM=-all-static
aarch64-linux-strip sapi/cgi/php-cgi
