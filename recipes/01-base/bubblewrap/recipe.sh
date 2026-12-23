pkgname="bubblewrap"
pkgver="0.13.1"
pkgrel="1"
pkgdesc="Unprivileged sandboxing tool for Flatpak and glibc compat containers"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libcap"
depends_musl="musl libcap"
makedepends="meson ninja"

source="https://github.com/containers/bubblewrap/releases/download/v${pkgver}/bubblewrap-${pkgver}.tar.xz"
sha256="0e85c8702248b8dd64144f594147553650cdd0e4c951690345faace79c217c4d"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dman=disabled \
        -Dselinux=disabled \
        -Dbash_completion=disabled \
        -Dzsh_completion=disabled \
        -Dtests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
