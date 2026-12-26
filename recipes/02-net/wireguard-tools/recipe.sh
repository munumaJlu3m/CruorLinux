pkgname="wireguard-tools"
pkgver="1.0.20260223"
pkgrel="1"
pkgdesc="Userspace configuration utilities for WireGuard VPN"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc bash iproute2"
depends_musl="musl bash iproute2"

source="https://git.zx2c4.com/wireguard-tools/snapshot/wireguard-tools-${pkgver}.tar.xz"
sha256="af459827b80bfd31b83b08077f4b5843acb7d18ad9a33a2ef532d3090f291fbf"

build() {
    make -C src -j"$BUILD_JOBS"
}

package() {
    make -C src DESTDIR="$PKGDIR" PREFIX=/usr WITH_BASHCOMPLETION=no WITH_WGQUICK=yes WITH_SYSTEMDUNITS=no install
}
