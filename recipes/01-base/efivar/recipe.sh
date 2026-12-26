pkgname="efivar"
pkgver="39"
pkgrel="1"
pkgdesc="Tools and libraries to manipulate EFI variables"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc"
triggers="ldconfig"

source="efivar-${pkgver}.tar.gz::https://github.com/rhboot/efivar/archive/refs/tags/${pkgver}.tar.gz"
sha256="c9edd15f2eeeea63232f3e669a48e992c7be9aff57ee22672ac31f5eca1609a6"

build() {
    make ENABLE_DOCS=0 LIBDIR=/usr/lib PREFIX=/usr -j"$BUILD_JOBS"
}

package() {
    make ENABLE_DOCS=0 LIBDIR=/usr/lib PREFIX=/usr DESTDIR="$PKGDIR" install
}
