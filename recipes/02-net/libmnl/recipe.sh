pkgname="libmnl"
pkgver="1.0.5"
pkgrel="1"
pkgdesc="Minimalistic user-space library oriented to Netlink developers"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://www.netfilter.org/projects/libmnl/files/libmnl-${pkgver}.tar.bz2"
sha256="274b9b919ef3152bfb3da3a13c950dd60d6e2bcd54230ffeca298d03b40d0525"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
