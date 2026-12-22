pkgname="bzip2"
pkgver="1.0.8"
pkgrel="1"
pkgdesc="High-quality block-sorting data compressor"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://sourceware.org/pub/bzip2/bzip2-${pkgver}.tar.gz"
sha256="ab5a03176ee106d3f0fa90e381da478ddae405918153cca248e682cd0c4a2269"

build() {
    sed -i 's@\(ln -s -f \)$(PREFIX)/bin/@\1@' Makefile
    sed -i "s@(PREFIX)/man@(PREFIX)/share/man@g" Makefile
    make -f Makefile-libbz2_so -j"$BUILD_JOBS" CC="${CC:-gcc}" CFLAGS="$CFLAGS -fPIC -D_FILE_OFFSET_BITS=64"
    make clean
    make -j"$BUILD_JOBS" CC="${CC:-gcc}" CFLAGS="$CFLAGS -D_FILE_OFFSET_BITS=64" bzip2 bzip2recover
}

package() {
    install -d "$PKGDIR/usr/bin" "$PKGDIR/usr/lib" "$PKGDIR/usr/include"
    install -m755 bzip2-shared "$PKGDIR/usr/bin/bzip2"
    install -m755 bzip2recover "$PKGDIR/usr/bin/bzip2recover"
    ln -sfn bzip2 "$PKGDIR/usr/bin/bunzip2"
    ln -sfn bzip2 "$PKGDIR/usr/bin/bzcat"
    install -m755 libbz2.so.1.0.8 "$PKGDIR/usr/lib/libbz2.so.1.0.8"
    ln -sfn libbz2.so.1.0.8 "$PKGDIR/usr/lib/libbz2.so.1.0"
    ln -sfn libbz2.so.1.0 "$PKGDIR/usr/lib/libbz2.so"
    install -m644 bzlib.h "$PKGDIR/usr/include/bzlib.h"
}

build_32() {
    make clean
    make -f Makefile-libbz2_so clean || true
    make -f Makefile-libbz2_so -j"$BUILD_JOBS" CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32 -fPIC -D_FILE_OFFSET_BITS=64" LDFLAGS="$LDFLAGS_COMMON"
}

package_32() {
    install -d "$PKGDIR/usr/lib32"
    install -m755 libbz2.so.1.0.8 "$PKGDIR/usr/lib32/libbz2.so.1.0.8"
    ln -sfn libbz2.so.1.0.8 "$PKGDIR/usr/lib32/libbz2.so.1.0"
    ln -sfn libbz2.so.1.0 "$PKGDIR/usr/lib32/libbz2.so"
}
