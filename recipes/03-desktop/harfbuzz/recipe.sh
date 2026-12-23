pkgname="harfbuzz"
pkgver="15.2.0"
pkgrel="1"
pkgdesc="OpenType text shaping engine"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs freetype glib"
depends_musl="musl gcc-libs freetype glib"
triggers="ldconfig"

source="https://github.com/harfbuzz/harfbuzz/releases/download/${pkgver}/harfbuzz-${pkgver}.tar.xz"
sha256="e2ec49090744383cdbe7df808c1cedaafba06a97be8dc4211fe546ba585f12cb"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dfreetype=enabled \
        -Dglib=enabled \
        -Dgobject=enabled \
        -Dcairo=disabled \
        -Dicu=disabled \
        -Dintrospection=disabled \
        -Ddocs=disabled \
        -Dtests=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
