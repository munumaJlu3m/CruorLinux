pkgname="dwl"
pkgver="0.9"
pkgrel="1"
pkgdesc="Minimalist dynamic tiling Wayland compositor (dwm for Wayland)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wlroots wayland libinput libdrm libxkbcommon xorg-xwayland xcb-util-wm foot fuzzel"
depends_musl="musl wlroots wayland libinput libdrm libxkbcommon xorg-xwayland xcb-util-wm foot fuzzel"

source="dwl-${pkgver}.tar.gz::https://codeberg.org/dwl/dwl/releases/download/v${pkgver}/dwl-v${pkgver}.tar.gz"
sha256="635c1c352c32f2e69d7acf95053ed6178e8614b51485f221bae78255b0bf3e3d"

prepare() {
    sed -i 's|wmenu-run|fuzzel|g; s|WLR_MODIFIER_ALT|WLR_MODIFIER_LOGO|g' config.def.h
}

build() {
    make PREFIX=/usr \
        XWAYLAND=-DXWAYLAND \
        XLIBS="xcb xcb-icccm" \
        -j"$BUILD_JOBS"
}

package() {
    make PREFIX=/usr DESTDIR="$PKGDIR" install
}
