pkgname="diffutils"
pkgver="3.12"
pkgrel="1"
pkgdesc="GNU file comparison utilities"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/diffutils/diffutils-${pkgver}.tar.xz"
sha256="7c8b7f9fc8609141fdea9cece85249d308624391ff61dedaf528fcb337727dfd"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
