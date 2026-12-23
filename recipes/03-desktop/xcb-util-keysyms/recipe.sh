pkgname="xcb-util-keysyms"
pkgver="0.4.1"
pkgrel="1"
pkgdesc="XCB keycode/keysym conversion library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb"
depends_musl="musl libxcb"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-keysyms-${pkgver}.tar.xz"
sha256="7c260a5294412aed429df1da2f8afd3bd07b7cba3fec772fba15a613a6d5c638"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
