pkgname="cairo"
pkgver="1.18.6"
pkgrel="1"
pkgdesc="2D graphics library with support for multiple output devices"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng libpng freetype fontconfig pixman glib libx11 libxext libxrender libxcb"
depends_musl="musl zlib-ng libpng freetype fontconfig pixman glib libx11 libxext libxrender libxcb"
triggers="ldconfig"

source="https://cairographics.org/releases/cairo-${pkgver}.tar.xz"
sha256="1c767308174337a74694da0f3ec069c271452163a1ef4540964c50c301f157d4"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Ddwrite=disabled \
        -Dfontconfig=enabled \
        -Dfreetype=enabled \
        -Dpng=enabled \
        -Dquartz=disabled \
        -Dxcb=enabled \
        -Dxlib=enabled \
        -Dzlib=enabled \
        -Dglib=enabled \
        -Dlzo=disabled \
        -Dspectre=disabled \
        -Dtests=disabled \
        -Dgtk_doc=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
