pkgname="mako"
pkgver="1.11.0"
pkgrel="1"
pkgdesc="Lightweight Wayland notification daemon"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland cairo pango gdk-pixbuf basu"
depends_musl="musl wayland cairo pango gdk-pixbuf basu"
makedepends="meson ninja pkgconf wayland-protocols"

source="mako-notify-${pkgver}.tar.gz::https://github.com/emersion/mako/releases/download/v${pkgver}/mako-${pkgver}.tar.gz"
sha256="e97eb5bd0dc6a9159019949f48b3db4e8781b56bd6377bd65827e1cb440a7def"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dsd-bus-provider=basu \
        -Dicons=enabled \
        -Dman-pages=disabled \
        -Dfish-completions=false \
        -Dzsh-completions=false \
        -Dbash-completions=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
