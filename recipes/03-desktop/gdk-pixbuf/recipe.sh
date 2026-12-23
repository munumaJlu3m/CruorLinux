pkgname="gdk-pixbuf"
pkgver="2.44.8"
pkgrel="1"
pkgdesc="Image loading library for GNOME/GTK/Flatpak"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib libpng"
depends_musl="musl glib libpng"
makedepends="meson ninja"
triggers="ldconfig"

source="https://download.gnome.org/sources/gdk-pixbuf/2.44/gdk-pixbuf-${pkgver}.tar.xz"
sha256="919f529512961a12e81cd4b4b466a48c3933469e7f9a310c6513cd4fb252ba3c"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dpng=enabled \
        -Dtiff=disabled \
        -Djpeg=disabled \
        -Dgif=disabled \
        -Dothers=disabled \
        -Dglycin=disabled \
        -Dbuiltin_loaders=png \
        -Dman=false \
        -Dtests=false \
        -Dinstalled_tests=false \
        -Dintrospection=disabled \
        -Ddocumentation=false \
        -Dgio_sniffing=false \
        -Dthumbnailer=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
