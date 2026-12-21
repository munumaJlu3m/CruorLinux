pkgname="m4"
pkgver="1.4.21"
pkgrel="1"
pkgdesc="GNU macro processor"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/m4/m4-${pkgver}.tar.xz"
sha256="f25c6ab51548a73a75558742fb031e0625d6485fe5f9155949d6486a2408ab66"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
