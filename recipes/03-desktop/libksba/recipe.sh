pkgname="libksba"
pkgver="1.9.2"
pkgrel="1"
pkgdesc="X.509 and CMS library for GnuPG"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libgpg-error"
depends_musl="musl libgpg-error"
triggers="ldconfig"

source="https://gnupg.org/ftp/gcrypt/libksba/libksba-${pkgver}.tar.bz2"
sha256="c7e7cf0fa8c556bcd80758bf2dc842bc023fd07461ea684789029db4252c1122"

build() {
    ./configure --prefix=/usr --disable-static --disable-doc
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/info"
}
