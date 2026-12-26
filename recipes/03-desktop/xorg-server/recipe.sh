pkgname="xorg-server"
pkgver="21.1.9"
pkgrel="2"
pkgdesc="X.Org X11 server"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc pixman libdrm libepoxy libglvnd mesa eudev libpciaccess libxfont2 libxkbfile libxshmfence libxcvt xkbcomp xkeyboard-config openssl libxau libxdmcp xtrans dbus"
depends_musl="musl pixman libdrm libepoxy libglvnd mesa eudev libpciaccess libxfont2 libxkbfile libxshmfence libxcvt xkbcomp xkeyboard-config openssl libxau libxdmcp xtrans dbus"
triggers="ldconfig"

source="https://www.x.org/releases/individual/xserver/xorg-server-${pkgver}.tar.xz"
sha256="ff697be2011b4c4966b7806929e51b7a08e9d33800d505305d26d9ccde4b533a"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dxorg=true \
        -Dxephyr=false \
        -Dxnest=false \
        -Dxvfb=false \
        -Dxwin=false \
        -Dxquartz=false \
        -Dglamor=true \
        -Dsystemd_logind=false \
        -Dudev=true \
        -Dudev_kms=true \
        -Dpciaccess=true \
        -Dint10=false \
        -Dsuid_wrapper=false \
        -Dsha1=libcrypto \
        -Dsecure-rpc=false \
        -Dxkb_dir=/usr/share/X11/xkb \
        -Dxkb_output_dir=/var/lib/xkb \
        -Dlog_dir=/var/log \
        -Ddefault_font_path=/usr/share/fonts/TTF,/usr/share/fonts \
        -Ddocs=false \
        -Ddevel-docs=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    rm -f "$PKGDIR/usr/lib/xorg/protocol.txt" "$PKGDIR/usr/share/man/man1/Xserver.1"
    install -d "$PKGDIR/var/lib/xkb"
}
