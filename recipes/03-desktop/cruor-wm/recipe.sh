pkgname="cruor-wm"
pkgver="0.1.2"
pkgrel="1"
pkgdesc="CruorLinux minimalist Wayland compositor (cruorwm), bottom bar (cruorbar), and dark themes"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wlroots wayland cairo pango pixman libxkbcommon xorg-xwayland fuzzel foot dejavu-fonts"
depends_musl="musl wlroots wayland cairo pango pixman libxkbcommon xorg-xwayland fuzzel foot dejavu-fonts"
makedepends="meson ninja pkgconf wayland-protocols"

source="cruor-wm-${pkgver}.tar.gz::https://github.com/munumaJlu3m/cruor-wm/archive/refs/tags/v${pkgver}.tar.gz"
sha256="6b52a88d6826f25c3e8c159f3e2c78ab3520e5010f420e05efcf226027b178e9"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dxwayland=enabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
