pkgname="iana-etc"
pkgver="20261218"
pkgrel="1"
pkgdesc="Network services and protocols databases (/etc/services, /etc/protocols)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"

source="https://github.com/Mic92/iana-etc/releases/download/${pkgver}/iana-etc-${pkgver}.tar.gz"
sha256="SKIP"

package() {
    install -Dm644 services "$PKGDIR/etc/services"
    install -Dm644 protocols "$PKGDIR/etc/protocols"
}
