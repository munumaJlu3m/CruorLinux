pkgname="startup-notification"
pkgver="0.12"
pkgrel="1"
pkgdesc="Application launch notification library for X11"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libx11 libxcb xcb-util"
depends_musl="musl libx11 libxcb xcb-util"
triggers="ldconfig"

source="https://www.freedesktop.org/software/startup-notification/releases/startup-notification-${pkgver}.tar.gz"
sha256="3c391f7e930c583095045cd2d10eb73a64f085c7fde9d260f2652c7cb3cfbe4a"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
