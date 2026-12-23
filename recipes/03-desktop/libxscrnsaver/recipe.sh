pkgname="libxscrnsaver"
pkgver="1.2.5"
pkgrel="1"
pkgdesc="X11 Screen Saver extension library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libx11 libxext"
depends_musl="musl libx11 libxext"
triggers="ldconfig"

source="https://www.x.org/releases/individual/lib/libXScrnSaver-${pkgver}.tar.xz"
sha256="5057365f847253e0e275871441e10ff7846c8322a5d88e1e187d326de1cd8d00"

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
    PKG_CONFIG_PATH="/usr/share/pkgconfig" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
