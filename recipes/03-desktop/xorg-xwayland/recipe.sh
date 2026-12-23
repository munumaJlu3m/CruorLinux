pkgname="xorg-xwayland"
pkgver="24.1.15"
pkgrel="1"
pkgdesc="X11 server running under Wayland (XWayland for Steam/Proton and legacy apps)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc openssl pixman libdrm libepoxy libglvnd mesa wayland libx11 libxau libxdmcp libxext libxfont2 libxkbfile libxshmfence libxcvt xkbcomp xkeyboard-config"
depends_musl="musl openssl pixman libdrm libepoxy libglvnd mesa wayland libx11 libxau libxdmcp libxext libxfont2 libxkbfile libxshmfence libxcvt xkbcomp xkeyboard-config"

source="https://xorg.freedesktop.org/archive/individual/xserver/xwayland-${pkgver}.tar.xz"
sha256="7311b4bcda22cfc19cb99680eb1c35cfc1ea885981310639f0429fe2948c122e"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dglamor=true \
        -Dglx=true \
        -Dxwayland_ei=false \
        -Dsha1=libcrypto \
        -Dsystemd_notify=false \
        -Dsecure-rpc=false \
        -Dxselinux=false \
        -Dlibunwind=false \
        -Dxvfb=false \
        -Dxkb_dir=/usr/share/X11/xkb \
        -Dxkb_bin_dir=/usr/bin \
        -Dxkb_output_dir=/var/lib/xkb
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    install -d "$PKGDIR/var/lib/xkb"
}
