pkgname="fontconfig"
pkgver="2.18.4"
pkgrel="1"
pkgdesc="Library for configuring and customizing font access"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc freetype expat"
depends_musl="musl freetype expat"
triggers="ldconfig fontcache"

source="https://gitlab.freedesktop.org/api/v4/projects/890/packages/generic/fontconfig/${pkgver}/fontconfig-${pkgver}.tar.xz"
sha256="95013637eff5f81d4871dd16cd098c273264c16d0f9f0b27cc43b81b2794bee3"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --buildtype=release \
        -Dxml-backend=expat \
        -Ddoc=disabled \
        -Dtests=disabled \
        -Dnls=disabled \
        -Dcache-build=disabled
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
        --sysconfdir=/etc \
        --localstatedir=/var \
        --buildtype=release \
        -Dxml-backend=expat \
        -Ddoc=disabled \
        -Dtests=disabled \
        -Dnls=disabled \
        -Dtools=disabled \
        -Dcache-build=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/bin" "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/etc" "$PKGDIR/var"
}
