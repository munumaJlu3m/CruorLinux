pkgname="libassuan"
pkgver="3.0.2"
pkgrel="1"
pkgdesc="IPC library used by GnuPG components"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libgpg-error"
depends_musl="musl libgpg-error"
triggers="ldconfig"

source="https://gnupg.org/ftp/gcrypt/libassuan/libassuan-${pkgver}.tar.bz2"
sha256="d2931cdad266e633510f9970e1a2f346055e351bb19f9b78912475b8074c36f6"

build() {
    ./configure --prefix=/usr --disable-static --disable-doc
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/info"
}
