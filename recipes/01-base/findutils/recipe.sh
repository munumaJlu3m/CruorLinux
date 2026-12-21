pkgname="findutils"
pkgver="4.11.0"
pkgrel="1"
pkgdesc="GNU basic directory searching utilities"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/findutils/findutils-${pkgver}.tar.xz"
sha256="bfd19cb06cc71f3352d567e90284d8cdac02ac89774bbeadf0b533b0c11432fd"

build() {
    ./configure --prefix=/usr --localstatedir=/var/lib/locate
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
