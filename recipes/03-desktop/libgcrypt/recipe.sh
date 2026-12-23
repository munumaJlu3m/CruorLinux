pkgname="libgcrypt"
pkgver="1.12.5"
pkgrel="1"
pkgdesc="General purpose cryptographic library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libgpg-error"
depends_musl="musl libgpg-error"
triggers="ldconfig"

source="https://gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-${pkgver}.tar.bz2"
sha256="e44f3071bd66b6b06b7982af42bef28001984f7ea240f9fa74b575202686cbdd"

build() {
    ./configure --prefix=/usr --disable-static --disable-doc
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/man" "$PKGDIR/usr/share/info"
}
