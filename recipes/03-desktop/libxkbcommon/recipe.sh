pkgname="libxkbcommon"
pkgver="1.13.3"
pkgrel="1"
pkgdesc="Keymap handling library for toolkits and Wayland compositors"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libxml2 xkeyboard-config libxcb"
depends_musl="musl libxml2 xkeyboard-config libxcb"
triggers="ldconfig"

source="libxkbcommon-${pkgver}.tar.gz::https://github.com/xkbcommon/libxkbcommon/archive/refs/tags/xkbcommon-${pkgver}.tar.gz"
sha256="b50339154ec5351fe985cfa874cd3367e1e656b2688a1f23f3ed856fbb94d6f2"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Denable-docs=false \
        -Denable-x11=true \
        -Denable-wayland=true \
        -Denable-bash-completion=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

build_32() {
    rm -rf build32
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    meson setup build32 \
        --prefix=/usr \
        --libdir=lib32 \
        --buildtype=release \
        -Denable-docs=false \
        -Denable-tools=false \
        -Denable-wayland=false \
        -Denable-x11=true \
        -Denable-bash-completion=false
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
