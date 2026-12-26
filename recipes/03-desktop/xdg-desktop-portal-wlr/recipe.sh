pkgname="xdg-desktop-portal-wlr"
pkgver="0.9.0"
pkgrel="2"
pkgdesc="xdg-desktop-portal backend for wlroots compositors"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc xdg-desktop-portal pipewire wayland inih libdrm mesa basu grim slurp"
depends_musl="musl xdg-desktop-portal pipewire wayland inih libdrm mesa basu grim slurp"

source="xdg-desktop-portal-wlr-${pkgver}.tar.gz::https://github.com/emersion/xdg-desktop-portal-wlr/releases/download/v${pkgver}/xdg-desktop-portal-wlr-${pkgver}.tar.gz"
sha256="45e5c2d1a80f622892a00c980aca4bc50b6966137886892529f935caf0724172"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dsd-bus-provider=basu \
        -Dsystemd=disabled \
        -Dman-pages=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    install -d "$PKGDIR/usr/share/xdg-desktop-portal"
    cat > "$PKGDIR/usr/share/xdg-desktop-portal/portals.conf" <<'EOF'
[preferred]
default=wlr
EOF
    ln -sf portals.conf "$PKGDIR/usr/share/xdg-desktop-portal/cruorwm-portals.conf"
}
