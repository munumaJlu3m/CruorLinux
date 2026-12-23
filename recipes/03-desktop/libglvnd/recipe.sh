pkgname="libglvnd"
pkgver="1.7.1"
pkgrel="1"
pkgdesc="The GL Vendor-Neutral Dispatch library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libx11 libxext xorgproto"
depends_musl="musl libx11 libxext xorgproto"
triggers="ldconfig"

source="https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v${pkgver}/libglvnd-v${pkgver}.tar.gz"
sha256="35e2829c5ade9191a27b11eb152c61ea7886fbb7b6ea76e46a88dd9dcc32b34a"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dx11=enabled \
        -Dglx=enabled \
        -Degl=true \
        -Dgles1=true \
        -Dgles2=true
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
        -Dx11=enabled \
        -Dglx=enabled \
        -Degl=true \
        -Dgles1=true \
        -Dgles2=true \
        -Dheaders=false
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include"
}
