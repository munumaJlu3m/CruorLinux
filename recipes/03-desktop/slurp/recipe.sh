pkgname="slurp"
pkgver="1.5.0"
pkgrel="1"
pkgdesc="Select a region in a Wayland compositor"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland cairo libxkbcommon"
depends_musl="musl wayland cairo libxkbcommon"

source="slurp-${pkgver}.tar.gz::https://github.com/emersion/slurp/releases/download/v${pkgver}/slurp-${pkgver}.tar.gz"
sha256="eeb282b2adc8db5614b852596340b69da6f3954cf6cfbdc4392da509c934208a"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dman-pages=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
