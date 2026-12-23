pkgname="cruor-wm"
pkgver="0.2.0"
pkgrel="1"
pkgdesc="CruorLinux minimalist Wayland compositor (cruorwm), bottom bar (cruorbar), configurable keybinds, and dark themes"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wlroots wayland cairo pango pixman libxkbcommon xorg-xwayland fuzzel foot dejavu-fonts"
depends_musl="musl wlroots wayland cairo pango pixman libxkbcommon xorg-xwayland fuzzel foot dejavu-fonts"
makedepends="meson ninja pkgconf wayland-protocols"

source="cruor-wm-${pkgver}.tar.gz::https://github.com/munumaJlu3m/cruor-wm/archive/refs/tags/v${pkgver}.tar.gz"
sha256="d537dbe3b8d038646183c28631f3d55b120d0fc974a51e44756e92372787c9dd"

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
