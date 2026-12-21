pkgname="make"
pkgver="4.4.1"
pkgrel="1"
pkgdesc="GNU Make build tool"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/make/make-${pkgver}.tar.gz"
sha256="dd16fb1d67bfab79a72f5e8390735c49e3e8e70b4945a15ab1f81ddb78658fb3"

build() {
    CFLAGS="${CFLAGS} -std=gnu17" ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
