pkgname="libxmu"
pkgver="1.3.1"
pkgrel="1"
pkgdesc="X11 miscellaneous utility library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libxext libxt libx11"
depends_musl="musl libxext libxt libx11"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXmu-${pkgver}.tar.xz"
sha256="81a99e94c4501e81c427cbaa4a11748b584933e94b7a156830c3621256857bc4"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
