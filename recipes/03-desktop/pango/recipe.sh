pkgname="pango"
pkgver="1.59.0"
pkgrel="1"
pkgdesc="Library for layout and rendering of internationalized text"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib cairo fribidi harfbuzz fontconfig freetype"
depends_musl="musl glib cairo fribidi harfbuzz fontconfig freetype"
triggers="ldconfig"

source="https://download.gnome.org/sources/pango/1.59/pango-${pkgver}.tar.xz"
sha256="83e24a8cb7fa42c7a679789bd9793179c9f1777524f25e301b77efd7d1f2bbc0"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dintrospection=disabled \
        -Dbuild-testsuite=false \
        -Dbuild-examples=false \
        -Dlibthai=disabled \
        -Ddocumentation=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
