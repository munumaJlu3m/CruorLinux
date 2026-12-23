pkgname="libxcb"
pkgver="1.17.0"
pkgrel="1"
pkgdesc="X11 C-language Binding library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libxau libxdmcp xcb-proto"
depends_musl="musl libxau libxdmcp xcb-proto"
triggers="ldconfig"

source="https://xorg.freedesktop.org/archive/individual/lib/libxcb-${pkgver}.tar.xz"
sha256="599ebf9996710fea71622e6e184f3a8ad5b43d0e5fa8c4e407123c88a59a6d55"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --without-doxygen --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig:/usr/share/pkgconfig" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --without-doxygen --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
