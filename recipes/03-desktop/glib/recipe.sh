pkgname="glib"
pkgver="2.90.2"
pkgrel="1"
pkgdesc="Low-level core C utility library (used by labwc and WirePlumber)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc pcre2 libffi zlib-ng util-linux"
depends_musl="musl pcre2 libffi zlib-ng util-linux"
triggers="ldconfig"

source="https://download.gnome.org/sources/glib/2.90/glib-${pkgver}.tar.xz"
sha256="edf473b4f5ee70a31d2410622ee605dc4a2c8c46dbc0ec53c9abbaf3960232fd"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dman-pages=disabled \
        -Ddtrace=disabled \
        -Dselinux=disabled \
        -Dlibmount=enabled \
        -Dintrospection=disabled \
        -Dtests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
