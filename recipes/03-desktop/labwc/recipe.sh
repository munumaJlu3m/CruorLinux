pkgname="labwc"
pkgver="0.20.3"
pkgrel="1"
pkgdesc="Lightweight Openbox-like Wayland window-stacking compositor"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wlroots wayland wayland-protocols seatd glib pango cairo pixman libxkbcommon libinput libxml2 libpng libsfdo libdrm libxcb xorg-xwayland"
depends_musl="musl wlroots wayland wayland-protocols seatd glib pango cairo pixman libxkbcommon libinput libxml2 libpng libsfdo libdrm libxcb xorg-xwayland"

source="labwc-${pkgver}.tar.gz::https://github.com/labwc/labwc/archive/refs/tags/${pkgver}.tar.gz"
sha256="1e70a5b74f149c5b47da76063dbdf967c44b2d7b6e94d3fdf65f70fc252f65c9"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dwerror=false \
        -Dxwayland=enabled \
        -Dsvg=disabled \
        -Dicon=enabled \
        -Dlabnag=disabled \
        -Dman-pages=disabled \
        -Dnls=disabled \
        -Dsystemd-session=disabled \
        -Dtest=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
