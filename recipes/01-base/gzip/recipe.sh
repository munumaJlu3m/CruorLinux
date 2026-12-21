pkgname="gzip"
pkgver="1.15"
pkgrel="1"
pkgdesc="GNU compression utility"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/gzip/gzip-${pkgver}.tar.xz"
sha256="9aa0cc780dec156b8282844833b342ab7cb08c25d2cd9a1869cdd0df31deff48"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
