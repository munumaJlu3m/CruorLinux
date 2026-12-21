pkgname="bash"
pkgver="5.3"
pkgrel="1"
pkgdesc="GNU Bourne Again SHell"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc readline ncurses"
depends_musl="musl readline ncurses"

source="https://mirrors.kernel.org/gnu/bash/bash-${pkgver}.tar.gz"
sha256="0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba"

build() {
    ./configure \
        --prefix=/usr \
        --without-bash-malloc \
        --with-installed-readline
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    ln -sfn bash "$PKGDIR/usr/bin/sh"
}
