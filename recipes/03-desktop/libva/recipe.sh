pkgname="libva"
pkgver="2.24.1"
pkgrel="1"
pkgdesc="Video Acceleration API (VA-API) library"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc libdrm libx11 libxext libxfixes wayland"
makedepends="meson ninja pkgconf"
triggers="ldconfig"

source="libva-${pkgver}.tar.gz::https://github.com/intel/libva/archive/refs/tags/${pkgver}.tar.gz"
sha256="0b4a3649ee8d683b9cce2ef094df4fb039d276c0cef7e49337c43d3b297b9f42"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dwith_x11=yes \
        -Dwith_wayland=yes \
        -Dwith_glx=no \
        -Denable_docs=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
