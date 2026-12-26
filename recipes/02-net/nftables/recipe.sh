pkgname="nftables"
pkgver="1.1.7"
pkgrel="1"
pkgdesc="Netfilter tables userspace packet filtering tool"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libmnl libnftnl readline"
depends_musl="musl libmnl libnftnl readline"
triggers="ldconfig"

source="https://www.netfilter.org/projects/nftables/files/nftables-${pkgver}.tar.xz"
sha256="a6fbf060d8d4fff001517a2b94f356bb4366bfbf0ba366366f9d27cc38caa58f"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --sbindir=/usr/bin \
        --sysconfdir=/etc \
        --disable-static \
        --disable-man-doc \
        --without-json \
        --with-mini-gmp \
        --with-cli=readline
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
