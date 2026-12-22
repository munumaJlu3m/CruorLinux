pkgname="bc"
pkgver="7.0.3"
pkgrel="1"
pkgdesc="Arbitrary precision numeric processing language"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://github.com/gavinhoward/bc/releases/download/${pkgver}/bc-${pkgver}.tar.gz"
sha256="6e59d1154d167f8073a56de58a5476cc6213a7672abdf4197b5cc9599d56cd43"

build() {
    CC="${CC:-gcc}" CFLAGS="${CFLAGS:-} -std=gnu17" ./configure.sh --prefix=/usr -G -O3 -H
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
