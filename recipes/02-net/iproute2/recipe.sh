pkgname="iproute2"
pkgver="7.3.0"
pkgrel="1"
pkgdesc="Linux networking utilities (ip, ss, tc)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="https://cdn.kernel.org/pub/linux/utils/net/iproute2/iproute2-${pkgver}.tar.xz"
sha256="5c1789d290bba048a6135ed1ab81b0402dd0fb528d1f1421765c42b1fc3d6289"

build() {
    sed -i 's/ARPD//' Makefile || true
    ./configure
    make -j"$BUILD_JOBS" SBINDIR=/usr/bin NETNS_RUN_DIR=/run/netns
}

package() {
    make SBINDIR=/usr/bin DESTDIR="$PKGDIR" install
}
