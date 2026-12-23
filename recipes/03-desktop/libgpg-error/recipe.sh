pkgname="libgpg-error"
pkgver="1.62"
pkgrel="1"
pkgdesc="Common error values for GnuPG components"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-${pkgver}.tar.bz2"
sha256="d83366a8b18ed79fcd8225bf5711bf7091edde40728b6a490b8ad0a7c012efd7"

build() {
    ./configure --prefix=/usr --disable-static --disable-nls --disable-doc --disable-tests
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/man" "$PKGDIR/usr/share/info" "$PKGDIR/usr/share/doc"
}
