pkgname="libpciaccess"
pkgver="0.19.1"
pkgrel="1"
pkgdesc="X11 PCI access library (used by libdrm and XWayland)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc zlib-ng"
depends_musl="musl zlib-ng"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libpciaccess-${pkgver}.tar.xz"
sha256="4fe577ca49bc019a6a7d2250ce17c1b9be50d8e3035959dd51f8c2cf900ebe49"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

build_32() {
    rm -rf build32
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    meson setup build32 --prefix=/usr --libdir=lib32 --buildtype=release
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include"
}
