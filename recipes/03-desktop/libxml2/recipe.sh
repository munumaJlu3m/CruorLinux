pkgname="libxml2"
pkgver="2.15.4"
pkgrel="1"
pkgdesc="XML C parser and toolkit"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc zlib-ng xz"
depends_musl="musl zlib-ng xz"
triggers="ldconfig"

source="https://download.gnome.org/sources/libxml2/2.15/libxml2-${pkgver}.tar.xz"
sha256="98087fd181d9070724f3fbc65c7377db03038eb92bd882374daff44940138821"

prepare() {
    sed -i "s/'git'/'false'/" meson.build
}

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dpython=disabled \
        -Ddocs=disabled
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
        -Dpython=disabled \
        -Ddocs=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/bin" "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
