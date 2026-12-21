pkgname="bison"
pkgver="3.8.2"
pkgrel="1"
pkgdesc="GNU general-purpose parser generator"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc m4"
depends_musl="musl m4"

source="https://mirrors.kernel.org/gnu/bison/bison-${pkgver}.tar.xz"
sha256="9bba0214ccf7f1079c5d59210045227bcf619519840ebfa80cd3849cff5a5bf2"

build() {
    ./configure --prefix=/usr --docdir=/usr/share/doc/bison
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
