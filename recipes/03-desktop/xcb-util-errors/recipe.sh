pkgname="xcb-util-errors"
pkgver="1.0.1"
pkgrel="1"
pkgdesc="XCB error string helper library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb"
depends_musl="musl libxcb"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-errors-${pkgver}.tar.xz"
sha256="5628c87b984259ad927bacd8a42958319c36bdf4b065887803c9d820fb80f357"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
