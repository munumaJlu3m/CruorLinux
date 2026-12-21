pkgname="libcap"
pkgver="2.78"
pkgrel="1"
pkgdesc="POSIX 1003.1e capabilities library and utilities"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/libs/security/linux-privs/libcap2/libcap-${pkgver}.tar.xz"
sha256="0d621e562fd932ccf67b9660fb018e468a683d7b827541df27813228c996bb11"

build() {
    make -j"$BUILD_JOBS" prefix=/usr lib=lib
}

package() {
    make prefix=/usr lib=lib DESTDIR="$PKGDIR" RAISE_SETFCAP=no install
}
