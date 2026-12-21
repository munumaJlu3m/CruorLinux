pkgname="ell"
pkgver="0.83"
pkgrel="1"
pkgdesc="Embedded Linux library (required by iwd)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/libs/ell/ell-${pkgver}.tar.xz"
sha256="39a562f5ab2768e69da1ffbb1f98a8eb3483baffc7d2ef6adc3705e4fd4e53fb"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
