pkgname="hwdata"
pkgver="0.412"
pkgrel="1"
pkgdesc="Hardware identification and configuration data (pci.ids, usb.ids, pnp.ids)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="hwdata-${pkgver}.tar.gz::https://github.com/vcrhonek/hwdata/archive/refs/tags/v${pkgver}.tar.gz"
sha256="f0c64cd7e31d70a5fb3a52e53ab50a61e74c0421a6381eaa45114eec3bde5fe7"

build() {
    ./configure --prefix=/usr --datadir=/usr/share
}

package() {
    make DESTDIR="$PKGDIR" install
}
