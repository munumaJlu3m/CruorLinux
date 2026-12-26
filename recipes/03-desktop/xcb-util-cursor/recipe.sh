pkgname="xcb-util-cursor"
pkgver="0.1.6"
pkgrel="1"
pkgdesc="XCB cursor utility library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb xcb-util-renderutil xcb-util-image"
depends_musl="musl libxcb xcb-util-renderutil xcb-util-image"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-cursor-${pkgver}.tar.xz"
sha256="fdeb8bd127873519be5cc70dcd0d3b5d33b667877200f9925a59fdcad8f7a933"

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
