pkgname="wl-clipboard"
pkgver="2.3.0"
pkgrel="1"
pkgdesc="Command-line copy/paste utilities for Wayland"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland wayland-protocols"
depends_musl="musl wayland wayland-protocols"

source="wl-clipboard-${pkgver}.tar.gz::https://github.com/bugaevc/wl-clipboard/archive/refs/tags/v${pkgver}.tar.gz"
sha256="b4dc560973f0cd74e02f817ffa2fd44ba645a4f1ea94b7b9614dacc9f895f402"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dzshcompletiondir=no \
        -Dfishcompletiondir=no
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
