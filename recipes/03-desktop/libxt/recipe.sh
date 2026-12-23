pkgname="libxt"
pkgver="1.3.1"
pkgrel="1"
pkgdesc="X11 Toolkit Intrinsics library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libsm libice libx11"
depends_musl="musl libsm libice libx11"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXt-${pkgver}.tar.xz"
sha256="e0a774b33324f4d4c05b199ea45050f87206586d81655f8bef4dba434d931288"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static --with-appdefaultdir=/usr/share/X11/app-defaults
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
