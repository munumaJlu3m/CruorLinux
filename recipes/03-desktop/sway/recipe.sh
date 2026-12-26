pkgname="sway"
pkgver="1.12"
pkgrel="1"
pkgdesc="Tiling Wayland compositor compatible with i3"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc wlroots json-c pcre2 wayland cairo pango gdk-pixbuf pixman libevdev libinput libdrm libxkbcommon basu seatd foot fuzzel"
depends_musl="musl wlroots json-c pcre2 wayland cairo pango gdk-pixbuf pixman libevdev libinput libdrm libxkbcommon basu seatd foot fuzzel"

source="sway-${pkgver}.tar.gz::https://github.com/swaywm/sway/releases/download/${pkgver}/sway-${pkgver}.tar.gz"
sha256="a7b1becc217433c11c6284d36bcea0687b87b77b0ed26a384565292ec321f2b1"

prepare() {
    if [ -f config.in ]; then
        sed -i 's|wmenu-run|fuzzel|g' config.in
    fi
}

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dwerror=false \
        -Ddefault-wallpaper=false \
        -Dzsh-completions=false \
        -Dbash-completions=false \
        -Dfish-completions=false \
        -Dtray=disabled \
        -Dgdk-pixbuf=enabled \
        -Dman-pages=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
