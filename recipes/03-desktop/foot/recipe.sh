pkgname="foot"
pkgver="1.28.0"
pkgrel="1"
pkgdesc="Fast, lightweight Wayland terminal emulator"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland wayland-protocols libxkbcommon pixman fontconfig fcft utf8proc ncurses dejavu-fonts"
depends_musl="musl wayland wayland-protocols libxkbcommon pixman fontconfig fcft utf8proc ncurses dejavu-fonts"

source="https://codeberg.org/dnkl/foot/releases/download/${pkgver}/foot-${pkgver}.tar.gz"
sha256="ee73c292a4b457004b38c2df178eac025ab0b849fdd9e13253c1f8b5cf110710"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Ddocs=disabled \
        -Dthemes=false \
        -Dgrapheme-clustering=enabled \
        -Dterminfo=disabled \
        -Dtests=false \
        -Dutmp-backend=none
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
