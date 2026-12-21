pkgname="expat"
pkgver="2.11.0"
pkgrel="1"
pkgdesc="Stream-oriented XML parser library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/libexpat/libexpat/releases/download/R_2_11_0/expat-${pkgver}.tar.gz"
sha256="b3e3fcbb629e4d357a9cc0af5b146b85959bcf1cefe87e529d2c0a9234be737f"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/usr/bin"
}
