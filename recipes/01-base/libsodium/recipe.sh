pkgname="libsodium"
pkgver="1.0.20"
pkgrel="1"
pkgdesc="Portable, cross-compilable cryptographic library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://download.libsodium.org/libsodium/releases/libsodium-${pkgver}.tar.gz"
sha256="ebb65ef6ca439333c2bb41a0c1990587288da07f6c7fd07cb3a18cc18d30ce19"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
