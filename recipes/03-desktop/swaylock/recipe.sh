pkgname="swaylock"
pkgver="1.8.6"
pkgrel="1"
pkgdesc="Screen locker for Wayland"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland libxkbcommon cairo gdk-pixbuf linux-pam"
depends_musl="musl wayland libxkbcommon cairo gdk-pixbuf linux-pam"
makedepends="meson ninja pkgconf wayland-protocols"

source="swaylock-${pkgver}.tar.gz::https://github.com/swaywm/swaylock/releases/download/v${pkgver}/swaylock-${pkgver}.tar.gz"
sha256="a15154348fef852fdb224112d137c393c826478b777f63479beb15e8d3812eaf"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dpam=enabled \
        -Dgdk-pixbuf=enabled \
        -Dman-pages=disabled \
        -Dzsh-completions=false \
        -Dbash-completions=false \
        -Dfish-completions=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
