pkgname="gperf"
pkgver="3.1"
pkgrel="1"
pkgdesc="GNU perfect hash function generator"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs"
depends_musl="musl"

source="https://mirrors.kernel.org/gnu/gperf/gperf-${pkgver}.tar.gz"
sha256="588546b945bba4b70b6a3a616e80b4ab466e3f33024a352fc2198112cdbb3ae2"

build() {
    CXXFLAGS="${CXXFLAGS:--O2 -pipe} -std=c++14" ./configure --prefix=/usr --docdir=/usr/share/doc/gperf
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/doc" "$PKGDIR/usr/share/info" "$PKGDIR/usr/share/man"
}
