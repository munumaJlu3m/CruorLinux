pkgname="xcb-util-image"
pkgver="0.4.1"
pkgrel="1"
pkgdesc="XCB utility library for XImage and SHM images"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb xcb-util"
depends_musl="musl libxcb xcb-util"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-image-${pkgver}.tar.xz"
sha256="ccad8ee5dadb1271fd4727ad14d9bd77a64e505608766c4e98267d9aede40d3d"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
