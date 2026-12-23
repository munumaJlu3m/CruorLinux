pkgname="xcb-proto"
pkgver="1.17.0"
pkgrel="1"
pkgdesc="XML-XCB protocol descriptions"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="python"
depends_musl="python"

source="https://xorg.freedesktop.org/archive/individual/proto/xcb-proto-${pkgver}.tar.xz"
sha256="2c1bacd2110f4799f74de6ebb714b94cf6f80fb112316b1219480fd22562148c"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    python3 -m compileall -f -q -s "$PKGDIR" --invalidation-mode=checked-hash "$PKGDIR/usr/lib"
}
