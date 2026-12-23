pkgname="fcft"
pkgver="3.3.3"
pkgrel="1"
pkgdesc="Simple library for font loading and glyph rasterization (foot/fuzzel)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc freetype fontconfig pixman harfbuzz utf8proc tllist"
depends_musl="musl freetype fontconfig pixman harfbuzz utf8proc tllist"
triggers="ldconfig"

source="https://codeberg.org/dnkl/fcft/releases/download/${pkgver}/fcft-${pkgver}.tar.gz"
sha256="bb298772d625e7d917373d541456f34f1957a9e22b16f17f64158b2c3816563c"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dgrapheme-shaping=enabled \
        -Drun-shaping=enabled \
        -Ddocs=disabled \
        -Dexamples=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
