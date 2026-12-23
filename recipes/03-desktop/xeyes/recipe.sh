pkgname="xeyes"
pkgver="1.3.1"
pkgrel="1"
pkgdesc="Classic X11 test client for verifying XWayland"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libx11 libxt libxext libxmu libxrender libxi"
depends_musl="musl libx11 libxt libxext libxmu libxrender libxi"

source="https://www.x.org/archive/individual/app/xeyes-${pkgver}.tar.xz"
sha256="5608d76b7b1aac5ed7f22f1b6b5ad74ef98c8693220f32b4b87dccee4a956eaa"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
