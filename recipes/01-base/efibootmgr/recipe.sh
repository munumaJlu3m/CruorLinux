pkgname="efibootmgr"
pkgver="18"
pkgrel="1"
pkgdesc="Linux user-space application to modify UEFI Boot Manager entries"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc efivar popt"
makedepends="efivar popt"

source="https://github.com/rhboot/efibootmgr/releases/download/${pkgver}/efibootmgr-${pkgver}.tar.bz2"
sha256="2b195f912aa353f0d11f21f207684c91460fbc37f9a4f2673e63e5e32d108b10"

build() {
    make EFIDIR=cruor EFI_LOADER=BOOTX64.EFI PREFIX=/usr -j"$BUILD_JOBS"
}

package() {
    install -d "$PKGDIR/usr/bin"
    install -m755 src/efibootmgr "$PKGDIR/usr/bin/efibootmgr"
    install -m755 src/efibootdump "$PKGDIR/usr/bin/efibootdump"
}
