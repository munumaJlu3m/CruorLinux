pkgname="cups"
pkgver="2.4.21"
pkgrel="1"
pkgdesc="Common UNIX Printing System client library (libcups for browser/GUI apps)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc openssl zlib-ng"
depends_musl="musl openssl zlib-ng"
triggers="ldconfig"

source="https://github.com/OpenPrinting/cups/releases/download/v${pkgver}/cups-${pkgver}-source.tar.gz"
sha256="7ec48cf2a818266a31f8c38cb4c986c689f7776605de83b352a55e7281bea70f"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --with-components=libcups \
        --with-tls=openssl \
        --with-dnssd=no \
        --disable-pam \
        --disable-dbus \
        --disable-libusb \
        --disable-libpaper \
        --without-ondemand \
        --without-systemd
    make -j"$BUILD_JOBS"
}

package() {
    make DSTROOT="$PKGDIR" install
}
