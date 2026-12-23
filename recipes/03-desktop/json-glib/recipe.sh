pkgname="json-glib"
pkgver="1.10.8"
pkgrel="1"
pkgdesc="JSON serialization library for GLib"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib"
depends_musl="musl glib"
makedepends="meson ninja"
triggers="ldconfig"

source="https://download.gnome.org/sources/json-glib/1.10/json-glib-${pkgver}.tar.xz"
sha256="55c5c141a564245b8f8fbe7698663c87a45a7333c2a2c56f06f811ab73b212dd"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dintrospection=disabled \
        -Ddocumentation=disabled \
        -Dgtk_doc=disabled \
        -Dman=false \
        -Dtests=false \
        -Dconformance=false \
        -Dnls=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
