pkgname="zstd"
pkgver="1.6.0"
pkgrel="1"
pkgdesc="Fast real-time Zstandard compression library and CLI"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/meta/zstd/releases/download/v${pkgver}/zstd-${pkgver}.tar.gz"
sha256="2ba599ae2a257976278e7e71e998433a387bfd18aa7b78678229fd5d84f5e9b8"

build() {
    make -j"$BUILD_JOBS" PREFIX=/usr LIBDIR=/usr/lib
}

package() {
    make PREFIX=/usr LIBDIR=/usr/lib DESTDIR="$PKGDIR" install
    rm -f "$PKGDIR/usr/lib/libzstd.a"
}

build_32() {
    make clean
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    make -j"$BUILD_JOBS" PREFIX=/usr LIBDIR=/usr/lib32 lib-mt
}

package_32() {
    make -C lib PREFIX=/usr LIBDIR=/usr/lib32 DESTDIR="$PKGDIR" install-shared install-pc
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/bin" "$PKGDIR/usr/share"
    rm -f "$PKGDIR/usr/lib32/libzstd.a"
}
