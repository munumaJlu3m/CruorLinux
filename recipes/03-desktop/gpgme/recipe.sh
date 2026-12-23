pkgname="gpgme"
pkgver="1.24.4"
pkgrel="1"
pkgdesc="GnuPG Made Easy library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libgpg-error libassuan gnupg"
depends_musl="musl libgpg-error libassuan gnupg"
triggers="ldconfig"

source="https://gnupg.org/ftp/gcrypt/gpgme/gpgme-${pkgver}.tar.bz2"
sha256="01cdf1b94a80a1a3d37aba1721281b01ceb8fbe9c75d98e7bb8187a1cbf0b24c"

build() {
    ./configure \
        --prefix=/usr \
        --disable-static \
        --enable-languages="" \
        --disable-gpg-test \
        --disable-gpgconf-test \
        --disable-gpgsm-test \
        --disable-g13-test
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/info"
}
