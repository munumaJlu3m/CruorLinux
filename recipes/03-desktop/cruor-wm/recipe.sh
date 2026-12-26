pkgname="cruor-wm"
pkgver="0.3.1"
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
sha256="560713929f4d03b2119d4417d60905d3a33eb71589315c8e02e8d9ee7ffdb091"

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
