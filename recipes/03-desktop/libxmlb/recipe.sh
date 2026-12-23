pkgname="libxmlb"
pkgver="0.3.30"
pkgrel="1"
pkgdesc="Library to help create and query binary XML blobs"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib xz zstd"
depends_musl="musl glib xz zstd"
makedepends="meson ninja"
triggers="ldconfig"

source="https://github.com/hughsie/libxmlb/releases/download/${pkgver}/libxmlb-${pkgver}.tar.xz"
sha256="2cb894b873aac5fc9e9b6228d4e795f7236d16e429ed2de8f95179a131be3a68"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dgtkdoc=false \
        -Dintrospection=false \
        -Dtests=false \
        -Dcli=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
