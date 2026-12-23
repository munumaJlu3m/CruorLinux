pkgname="xcb-util-renderutil"
pkgver="0.3.10"
pkgrel="1"
pkgdesc="XCB Render extension convenience library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb"
depends_musl="musl libxcb"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-renderutil-${pkgver}.tar.xz"
sha256="3e15d4f0e22d8ddbfbb9f5d77db43eacd7a304029bf25a6166cc63caa96d04ba"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
