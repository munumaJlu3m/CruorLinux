pkgname="fuzzel"
pkgver="1.15.0"
pkgrel="1"
pkgdesc="Fast Wayland application launcher with minimal dependencies"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland wayland-protocols libxkbcommon pixman fontconfig fcft libpng cairo"
depends_musl="musl wayland wayland-protocols libxkbcommon pixman fontconfig fcft libpng cairo"

source="https://codeberg.org/dnkl/fuzzel/releases/download/${pkgver}/fuzzel-${pkgver}.tar.gz"
sha256="11bee600e19ee1638db592e41980445673224716fbedbd0213b25153325f4182"

prepare() {
    sed -i "/subdir('doc')/d" meson.build
}

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Denable-cairo=enabled \
        -Dpng-backend=libpng \
        -Dsvg-backend=nanosvg
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
