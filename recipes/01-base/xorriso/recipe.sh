pkgname="xorriso"
pkgver="1.5.6.pl02"
pkgrel="1"
pkgdesc="ISO-9660 rockridge/hybrid image creator and manipulator"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc zlib-ng bzip2"

source="https://ftp.gnu.org/gnu/xorriso/xorriso-${pkgver}.tar.gz"
sha256="786f9f5df9865cc5b0c1fecee3d2c0f5e04cab8c9a859bd1c9c7ccd4964fdae1"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
