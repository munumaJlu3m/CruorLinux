pkgname="mtdev"
pkgver="1.1.7"
pkgrel="1"
pkgdesc="Multitouch Protocol Translation Library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://bitmath.org/code/mtdev/mtdev-${pkgver}.tar.bz2"
sha256="a107adad2101fecac54ac7f9f0e0a0dd155d954193da55c2340c97f2ff1d814e"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
