pkgname="brightnessctl"
pkgver="0.5.1"
pkgrel="1"
pkgdesc="Lightweight CLI for reading and controlling device brightness"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"

source="brightnessctl-${pkgver}.tar.gz::https://github.com/Hummer12007/brightnessctl/archive/refs/tags/${pkgver}.tar.gz"
sha256="a68869e23f56ac4f2e28f1783002810ddbf10f95e1af9b48b2912fb169f46994"

build() {
    make PREFIX=/usr UDEVDIR=/usr/lib/udev/rules.d
}

package() {
    make PREFIX=/usr UDEVDIR=/usr/lib/udev/rules.d DESTDIR="$PKGDIR" install
}
