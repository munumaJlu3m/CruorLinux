pkgname="i3"
pkgver="4.25.1"
pkgrel="1"
pkgdesc="Improved tiling X11 window manager"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc xorg-server xf86-input-libinput st startup-notification libev yajl pcre2 libxkbcommon cairo pango glib libxcb xcb-util xcb-util-cursor xcb-util-keysyms xcb-util-wm xcb-util-xrm"
depends_musl="musl xorg-server xf86-input-libinput st startup-notification libev yajl pcre2 libxkbcommon cairo pango glib libxcb xcb-util xcb-util-cursor xcb-util-keysyms xcb-util-wm xcb-util-xrm"

source="https://i3wm.org/downloads/i3-${pkgver}.tar.xz"
sha256="4a742bbe81b9e5ee6057f42a8e3c691d88894e93f1a5d81fe239128512ac05c0"

prepare() {
    sed -i 's|Mod1|Mod4|g' etc/config
}

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Ddocs=false \
        -Dmans=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
