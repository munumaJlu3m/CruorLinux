pkgname="libdrm"
pkgver="2.4.134"
pkgrel="1"
pkgdesc="Userspace interface to kernel DRM services"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libpciaccess"
depends_musl="musl libpciaccess"
triggers="ldconfig"

source="https://dri.freedesktop.org/libdrm/libdrm-${pkgver}.tar.xz"
sha256="ac5e74d157830eb8bee44c6a6bf3ad49774ef0dd2a72bdad74a8f20308b52a95"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dudev=true \
        -Dvalgrind=disabled \
        -Dman-pages=disabled \
        -Dtests=false \
        -Dnouveau=enabled \
        -Damdgpu=enabled \
        -Dradeon=disabled \
        -Dvmwgfx=disabled \
        -Domap=disabled \
        -Dexynos=disabled \
        -Dfreedreno=disabled \
        -Dtegra=disabled \
        -Detnaviv=disabled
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
        -Dudev=false \
        -Dvalgrind=disabled \
        -Dman-pages=disabled \
        -Dtests=false \
        -Dnouveau=enabled \
        -Damdgpu=enabled \
        -Dradeon=disabled \
        -Dvmwgfx=disabled \
        -Domap=disabled \
        -Dexynos=disabled \
        -Dfreedreno=disabled \
        -Dtegra=disabled \
        -Detnaviv=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
