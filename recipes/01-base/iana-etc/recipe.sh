pkgname="iana-etc"
pkgver="20261218"
pkgrel="1"
pkgdesc="Network services and protocols databases (/etc/services, /etc/protocols)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"

source="https://github.com/Mic92/iana-etc/releases/download/${pkgver}/iana-etc-${pkgver}.tar.gz"
sha256="2d35a6d23944366274dab9658cd9486c5e4cd1efe1fe812e5bebbea7eeabdfa5"

package() {
    install -Dm644 services "$PKGDIR/etc/services"
    install -Dm644 protocols "$PKGDIR/etc/protocols"
}
