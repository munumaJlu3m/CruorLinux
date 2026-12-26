pkgname="libnftnl"
pkgver="1.3.2"
pkgrel="1"
pkgdesc="Netfilter library providing interface to the nf_tables subsystem"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libmnl"
depends_musl="musl libmnl"
triggers="ldconfig"

source="https://www.netfilter.org/projects/libnftnl/files/libnftnl-${pkgver}.tar.xz"
sha256="c97abc3409f8fa396b4462b2bb7f147a3a47a4ddc97cfa0b2f18890c9cfde8b0"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
