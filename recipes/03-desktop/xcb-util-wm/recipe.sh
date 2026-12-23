pkgname="xcb-util-wm"
pkgver="0.4.2"
pkgrel="1"
pkgdesc="XCB window manager helpers (ewmh, icccm)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb"
depends_musl="musl libxcb"
triggers="ldconfig"

source="https://xcb.freedesktop.org/dist/xcb-util-wm-${pkgver}.tar.xz"
sha256="62c34e21d06264687faea7edbf63632c9f04d55e72114aa4a57bb95e4f888a0b"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
