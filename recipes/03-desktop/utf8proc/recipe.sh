pkgname="utf8proc"
pkgver="2.11.3"
pkgrel="1"
pkgdesc="Clean C library for processing UTF-8 Unicode data"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="utf8proc-${pkgver}.tar.gz::https://github.com/JuliaStrings/utf8proc/archive/refs/tags/v${pkgver}.tar.gz"
sha256="abfed50b6d4da51345713661370290f4f4747263ee73dc90356299dfc7990c78"

build() {
    cmake -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
