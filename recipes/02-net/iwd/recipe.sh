pkgname="iwd"
pkgver="3.12"
pkgrel="1"
pkgdesc="Lightweight wireless daemon for Linux"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc ell dbus readline"
depends_musl="musl ell dbus readline"

source="https://cdn.kernel.org/pub/linux/network/wireless/iwd-${pkgver}.tar.xz"
sha256="d89a5e45c7180170e19be828f9e944a768c593758094fc57a358d0e7c4cb1a49"

build() {
    ./configure \
        --prefix=/usr \
        --libexecdir=/usr/libexec \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --enable-external-ell \
        --disable-systemd-service \
        --disable-manual-pages
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
