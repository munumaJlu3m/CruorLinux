pkgname="nspr"
pkgver="4.41"
pkgrel="1"
pkgdesc="Netscape Portable Runtime library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://ftp.mozilla.org/pub/nspr/releases/v${pkgver}/src/nspr-${pkgver}.tar.gz"
sha256="c562b8ddfe93704b7dc077be013f01448fdc6c124b1821c0f10471a71cb2e9e6"

prepare() {
    cd nspr
    sed -ri '/^RELEASE/s/^/#/' pr/src/misc/Makefile.in
    sed -i 's|$(LIBRARY) ||' config/rules.mk
}

build() {
    cd nspr
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --with-mozilla \
        --with-pthreads \
        --enable-64bit
    make -j"$BUILD_JOBS"
}

package() {
    cd nspr
    make DESTDIR="$PKGDIR" install
    rm -f "$PKGDIR"/usr/lib/*.a
}
