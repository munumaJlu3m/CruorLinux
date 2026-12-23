pkgname="egl-gbm"
pkgver="1.1.4"
pkgrel="1"
pkgdesc="GBM EGL External Platform library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libglvnd eglexternalplatform libdrm mesa"
depends_musl="musl libglvnd eglexternalplatform libdrm mesa"
triggers="ldconfig"

source="egl-gbm-${pkgver}.tar.gz::https://github.com/NVIDIA/egl-gbm/archive/refs/tags/${pkgver}.tar.gz"
sha256="9738d7961550a67f2fcca5923374d1869ac214e00e96da6393b7206e3ef293e0"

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
