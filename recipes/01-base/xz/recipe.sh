pkgname="xz"
pkgver="5.8.5"
pkgrel="1"
pkgdesc="XZ Utils compression library and CLI"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/tukaani-project/xz/releases/download/v${pkgver}/xz-${pkgver}.tar.xz"
sha256="753b33d20371fc0765e202763ef7771000b255fcb0b73951cf8c2baa86be47d2"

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
