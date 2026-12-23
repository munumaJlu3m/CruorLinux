pkgname="egl-x11"
pkgver="1.0.7"
pkgrel="1"
pkgdesc="X11 and XCB EGL External Platform libraries"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libglvnd eglexternalplatform libdrm mesa libx11 libxcb"
depends_musl="musl libglvnd eglexternalplatform libdrm mesa libx11 libxcb"
triggers="ldconfig"

source="egl-x11-${pkgver}.tar.gz::https://github.com/NVIDIA/egl-x11/archive/refs/tags/v${pkgver}.tar.gz"
sha256="eea8a2ecac5fc6b4b45fef37680b6087a87ea9b8a6a3b43f31d81dc5e9ce46ea"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

build_32() {
    rm -rf build32
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_PATH="/usr/share/pkgconfig" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    meson setup build32 \
        --prefix=/usr \
        --libdir=lib32 \
        --buildtype=release
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
