pkgname="grep"
pkgver="3.12"
pkgrel="1"
pkgdesc="GNU grep pattern matching utilities"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/grep/grep-${pkgver}.tar.xz"
sha256="2649b27c0e90e632eadcd757be06c6e9a4f48d941de51e7c0f83ff76408a07b9"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
