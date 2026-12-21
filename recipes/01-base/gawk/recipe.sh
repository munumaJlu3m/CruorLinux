pkgname="gawk"
pkgver="5.4.2"
pkgrel="1"
pkgdesc="GNU awk pattern scanning and processing language"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc readline"
depends_musl="musl readline"

source="https://mirrors.kernel.org/gnu/gawk/gawk-${pkgver}.tar.xz"
sha256="b95e4909533b5f988c6b5e5539b3b3ddf76e7d7df02ca2e5b5b7d6f62db78e6a"

build() {
    sed -i 's/extras//' Makefile.in
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
