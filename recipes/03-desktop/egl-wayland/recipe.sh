pkgname="egl-wayland"
pkgver="1.1.24"
pkgrel="1"
pkgdesc="Wayland EGL External Platform library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libglvnd eglexternalplatform libdrm wayland"
depends_musl="musl libglvnd eglexternalplatform libdrm wayland"
triggers="ldconfig"

source="egl-wayland-${pkgver}.tar.gz::https://github.com/NVIDIA/egl-wayland/archive/refs/tags/${pkgver}.tar.gz"
sha256="4297ebcbe1476347519971c41be648e748aee0e2fdbff4a84bd3b52ef665dcab"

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
    rm -rf build32 .pc-scanner
    mkdir -p .pc-scanner
    ln -sfn /usr/lib/pkgconfig/wayland-scanner.pc .pc-scanner/wayland-scanner.pc
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_PATH="/usr/share/pkgconfig:$PWD/.pc-scanner" \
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
