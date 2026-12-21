pkgname="ca-certificates"
pkgver="2026.12"
pkgrel="1"
pkgdesc="Mozilla CA certificate bundle for OpenSSL/TLS"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="openssl"
depends_musl="openssl"

source="https://curl.se/ca/cacert.pem"
sha256="SKIP"

package() {
    install -Dm644 "$SRCDIR/cacert.pem" "$PKGDIR/etc/ssl/certs/ca-certificates.crt"
    install -d "$PKGDIR/etc/ssl"
    ln -sfn certs/ca-certificates.crt "$PKGDIR/etc/ssl/cert.pem"
}
