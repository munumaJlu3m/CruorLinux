pkgname="xtrans"
pkgver="1.6.0"
pkgrel="1"
pkgdesc="X transport library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="xorgproto"
depends_musl="xorgproto"

source="https://www.x.org/archive/individual/lib/xtrans-${pkgver}.tar.xz"
sha256="faafea166bf2451a173d9d593352940ec6404145c5d1da5c213423ce4d359e92"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
