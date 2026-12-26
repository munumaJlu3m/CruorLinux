pkgname="cruor-wm"
pkgver="0.4.0"
pkgrel="1"
pkgdesc="CruorLinux minimalist Wayland compositor (cruorwm), configurable bar (cruorbar), keybinds, and dark themes"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wlroots wayland cairo pango pixman libxkbcommon xorg-xwayland fuzzel foot dejavu-fonts"
depends_musl="musl wlroots wayland cairo pango pixman libxkbcommon xorg-xwayland fuzzel foot dejavu-fonts"
makedepends="meson ninja pkgconf wayland-protocols"

source="cruor-wm-${pkgver}.tar.gz::https://github.com/munumaJlu3m/cruor-wm/archive/refs/tags/v${pkgver}.tar.gz"
sha256="cc60b9ad3609a34a82cccab8f51da22ebad6f297048f12c1a915683e4c02aa72"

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
