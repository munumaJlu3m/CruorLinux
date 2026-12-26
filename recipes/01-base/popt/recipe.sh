pkgname="popt"
pkgver="1.19"
pkgrel="1"
pkgdesc="Command line option parsing library"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc"
triggers="ldconfig"

source="https://ftp.osuosl.org/pub/rpm/popt/releases/popt-1.x/popt-${pkgver}.tar.gz"
sha256="c25a4838fc8e4c1c8aacb8bd620edb3084a3d63bf8987fdad3ca2758c63240f9"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
