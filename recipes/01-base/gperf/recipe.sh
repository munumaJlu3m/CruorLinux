pkgname="gperf"
pkgver="3.3"
pkgrel="1"
pkgdesc="Perfect hash function generator (build dep for eudev)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://ftp.gnu.org/gnu/gperf/gperf-${pkgver}.tar.gz"
sha256="SKIP"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
