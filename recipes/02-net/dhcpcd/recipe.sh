pkgname="dhcpcd"
pkgver="10.5.3"
pkgrel="1"
pkgdesc="Lightweight RFC2131-compliant DHCP/DHCPv6 client"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc eudev"
depends_musl="musl eudev"

source="https://github.com/NetworkConfiguration/dhcpcd/releases/download/v${pkgver}/dhcpcd-${pkgver}.tar.xz"
sha256="SKIP"

build() {
    ./configure \
        --prefix=/usr \
        --sbindir=/usr/bin \
        --sysconfdir=/etc \
        --dbdir=/var/lib/dhcpcd \
        --runstatedir=/run/dhcpcd \
        --privsepuser=nobody
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
