pkgname="bluez"
pkgver="5.86"
pkgrel="1"
pkgdesc="Official Linux Bluetooth protocol stack"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib dbus eudev ell readline libcap"
depends_musl="musl glib dbus eudev ell readline libcap"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/bluetooth/bluez-${pkgver}.tar.xz"
sha256="99f144540c6070591e4c53bcb977eb42664c62b7b36cb35a29cf72ded339621d"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --enable-library \
        --enable-tools \
        --enable-udev \
        --enable-external_ell \
        --disable-obex \
        --disable-cups \
        --disable-mesh \
        --disable-midi \
        --disable-systemd \
        --disable-manpages \
        --with-udevdir=/usr/lib/udev \
        --with-dbusconfdir=/usr/share
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    install -d "$PKGDIR/etc/bluetooth"
    install -m644 src/main.conf "$PKGDIR/etc/bluetooth/main.conf"
}
