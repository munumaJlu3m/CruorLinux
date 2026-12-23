pkgname="libice"
pkgver="1.1.2"
pkgrel="1"
pkgdesc="X11 Inter-Client Exchange library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc xtrans xorgproto"
depends_musl="musl xtrans xorgproto"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libICE-${pkgver}.tar.xz"
sha256="974e4ed414225eb3c716985df9709f4da8d22a67a2890066bc6dfc89ad298625"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
