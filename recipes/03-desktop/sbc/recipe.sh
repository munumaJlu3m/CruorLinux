pkgname="sbc"
pkgver="2.2"
pkgrel="1"
pkgdesc="Bluetooth Low Complexity Subband Codec library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/bluetooth/sbc-${pkgver}.tar.xz"
sha256="a1ada76ef35e5af9c2fbd063754dc9e37a8d989417c6eb1ecebb089b1383ae9e"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static --disable-tester
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
