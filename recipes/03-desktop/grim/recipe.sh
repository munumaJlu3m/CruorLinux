pkgname="grim"
pkgver="1.4.0"
pkgrel="1"
pkgdesc="Grab images from a Wayland compositor"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland libpng libjpeg-turbo pixman"
depends_musl="musl wayland libpng libjpeg-turbo pixman"

source="grim-${pkgver}.tar.gz::https://gitlab.freedesktop.org/emersion/grim/-/releases/v${pkgver}/downloads/grim-${pkgver}.tar.gz"
sha256="b6786e889ed93568634189a59f6b6429c041bf74883c10e8b6e2ed6772ae7ffb"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Djpeg=enabled \
        -Dman-pages=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
