pkgname="xdg-dbus-proxy"
pkgver="0.1.9"
pkgrel="1"
pkgdesc="Filtering proxy for D-Bus connections used by Flatpak"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib dbus"
depends_musl="musl glib dbus"
makedepends="meson ninja"

source="xdg-dbus-proxy-${pkgver}.tar.gz::https://github.com/flatpak/xdg-dbus-proxy/archive/refs/tags/${pkgver}.tar.gz"
sha256="88e793b5f89a4ff55c7212d8f9cda38fcf8434614bd05669d4c6562622d63bdd"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dman=disabled \
        -Dtests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
