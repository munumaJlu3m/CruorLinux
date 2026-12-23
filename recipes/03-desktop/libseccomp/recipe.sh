pkgname="libseccomp"
pkgver="2.6.2"
pkgrel="1"
pkgdesc="Enhanced seccomp library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
makedepends="gperf"
triggers="ldconfig"

source="https://github.com/seccomp/libseccomp/releases/download/v${pkgver}/libseccomp-${pkgver}.tar.gz"
sha256="6b845d352c6d7887d8d134c43d86850d40f5dcee11ad1675c18197ae4d869d42"

build() {
    ./configure --prefix=/usr --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/man"
}
