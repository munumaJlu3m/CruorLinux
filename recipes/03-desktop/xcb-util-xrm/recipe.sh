pkgname="xcb-util-xrm"
pkgver="1.3"
pkgrel="1"
pkgdesc="XCB utility library for X resource manager"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxcb xcb-util libx11"
depends_musl="musl libxcb xcb-util libx11"
triggers="ldconfig"

source="https://github.com/Airblader/xcb-util-xrm/releases/download/v${pkgver}/xcb-util-xrm-${pkgver}.tar.gz"
sha256="0129f74c327ae65e2f4ad4002f300b4f02c9aff78c00997f1f1c5a430f922f34"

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
