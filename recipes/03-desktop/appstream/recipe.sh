pkgname="appstream"
pkgver="1.2.4"
pkgrel="1"
pkgdesc="Provides a standard for creating app stores across distributions"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib curl libxml2 libxmlb libfyaml zstd"
depends_musl="musl glib curl libxml2 libxmlb libfyaml zstd"
makedepends="meson ninja gperf"
triggers="ldconfig"

source="appstream-${pkgver}.tar.gz::https://github.com/ximion/appstream/archive/refs/tags/v${pkgver}.tar.gz"
sha256="c29d7f1985082ce1726b6b52e57197e49a4b194dff6afe54e191596d3ed66442"

prepare() {
    # Skip i18n/itstool XML metainfo validation (keeps appstream free of itstool/gettext build bloat)
    sed -i "/subdir('data\/')/d; /subdir('po\/')/d" meson.build
}

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dstemming=false \
        -Dsystemd=false \
        -Dapidocs=false \
        -Dinstall-docs=false \
        -Dman=false \
        -Dgir=false \
        -Dblake3-support=false \
        -Dbash-completion=false \
        -Dtools=false \
        -Ddisplay-detection=none
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
