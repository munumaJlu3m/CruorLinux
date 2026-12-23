pkgname="libxtst"
pkgver="1.2.6"
pkgrel="1"
pkgdesc="X11 Testing -- Resource extension library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libx11 libxext libxi"
depends_musl="musl libx11 libxext libxi"
triggers="ldconfig"

source="https://www.x.org/releases/individual/lib/libXtst-${pkgver}.tar.xz"
sha256="f94f0b37c07d80d877f3eda2c2405cc7e62aa9842f6310354aa349e3d66a4fe5"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static --disable-specs
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_PATH="/usr/share/pkgconfig" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --disable-static --disable-specs
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
