pkgname="freetype"
pkgver="2.15.0"
pkgrel="1"
pkgdesc="Font rasterization engine"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc zlib-ng bzip2 libpng"
depends_musl="musl zlib-ng bzip2 libpng"
triggers="ldconfig"

source="https://downloads.sourceforge.net/freetype/freetype-${pkgver}.tar.xz"
sha256="93cd47eb719c325107f2d3cf087d06299e944c3b48a40b55537302304dea1dd5"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dharfbuzz=disabled \
        -Dbrotli=disabled \
        -Dtests=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

build_32() {
    rm -rf build32
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    meson setup build32 \
        --prefix=/usr \
        --libdir=lib32 \
        --buildtype=release \
        -Dharfbuzz=disabled \
        -Dbrotli=disabled \
        -Dtests=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/bin" "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
