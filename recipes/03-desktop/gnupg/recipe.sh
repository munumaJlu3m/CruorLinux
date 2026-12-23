pkgname="gnupg"
pkgver="2.5.25"
pkgrel="1"
pkgdesc="GNU Privacy Guard (gpg/gpgv for Flatpak/OSTree verification)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libgpg-error libgcrypt libassuan libksba npth zlib-ng bzip2 readline"
depends_musl="musl libgpg-error libgcrypt libassuan libksba npth zlib-ng bzip2 readline"

source="https://gnupg.org/ftp/gcrypt/gnupg/gnupg-${pkgver}.tar.bz2"
sha256="cb92f9dd4815d2206682a0eb93e9dec884cf9bcead374ae6a7ca91df9f250091"

build() {
    ./configure \
        --prefix=/usr \
        --sysconfdir=/etc \
        --disable-doc \
        --disable-nls \
        --disable-tests \
        --disable-sqlite \
        --disable-ldap \
        --disable-gnutls \
        --disable-ntbtls \
        --disable-card-support \
        --disable-ccid-driver
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/man" "$PKGDIR/usr/share/info" "$PKGDIR/usr/share/doc"
}
