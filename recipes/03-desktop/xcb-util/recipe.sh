pkgname="xcb-util"
pkgver="0.4.1"
pkgrel="1"
pkgdesc="Utility libraries for XCB"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb"
depends_musl="musl libxcb"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-${pkgver}.tar.xz"
sha256="5abe3bbbd8e54f0fa3ec945291b7e8fa8cfd3cccc43718f8758430f94126e512"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
