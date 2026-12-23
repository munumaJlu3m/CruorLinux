pkgname="wlroots"
pkgver="0.20.2"
pkgrel="1"
pkgdesc="Modular Wayland compositor library (explicit sync & seatd support)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wayland wayland-protocols seatd eudev libdrm pixman libxkbcommon libinput libdisplay-info libliftoff lcms2 libglvnd vulkan-loader mesa xcb-util-wm xcb-util-renderutil xcb-util-errors xorg-xwayland"
depends_musl="musl wayland wayland-protocols seatd eudev libdrm pixman libxkbcommon libinput libdisplay-info libliftoff lcms2 libglvnd vulkan-loader mesa xcb-util-wm xcb-util-renderutil xcb-util-errors xorg-xwayland"
triggers="ldconfig"

source="https://gitlab.freedesktop.org/wlroots/wlroots/-/releases/${pkgver}/downloads/wlroots-${pkgver}.tar.gz"
sha256="80c567d2ed4efb2cfa6b077f22c7a710d9c78ba4e185a75e8694001114af0733"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dwerror=false \
        -Dxwayland=enabled \
        -Dexamples=false \
        -Dsession=enabled \
        -Dcolor-management=enabled \
        -Dlibliftoff=enabled \
        -Dxcb-errors=enabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
