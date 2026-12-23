pkgname="dosfstools"
pkgver="4.2"
pkgrel="1"
pkgdesc="FAT filesystem utilities (mkfs.fat, fsck.fat) for EFI System Partitions"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc"

source="https://github.com/dosfstools/dosfstools/releases/download/v${pkgver}/dosfstools-${pkgver}.tar.gz"
sha256="64926eebf90092dca21b14259a5301b7b98e7b1943e8a201c7d726084809b527"

build() {
    ./configure \
        --prefix=/usr \
        --sbindir=/usr/bin \
        --enable-compat-symlinks \
        --mandir=/usr/share/man
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
