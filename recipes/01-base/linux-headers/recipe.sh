pkgname="linux-headers"
pkgver="6.18.70"
pkgrel="1"
pkgdesc="Sanitized Linux kernel UAPI headers for userspace"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="filesystem"
depends_musl="filesystem"

source="https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${pkgver}.tar.xz"
sha256="92226180b2aebb92a50e71842f84d94d032ac5bbca38adbb9fd975ddeba4c31c"

build() {
    make mrproper
    make headers
    find usr/include -type f ! -name '*.h' -delete
}

package() {
    install -d "$PKGDIR/usr"
    cp -a usr/include "$PKGDIR/usr/"
}
