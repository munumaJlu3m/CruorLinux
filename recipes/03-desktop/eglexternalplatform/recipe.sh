pkgname="eglexternalplatform"
pkgver="1.2.1"
pkgrel="1"
pkgdesc="EGL External Platform Interface headers"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="eglexternalplatform-${pkgver}.tar.gz::https://github.com/NVIDIA/eglexternalplatform/archive/refs/tags/${pkgver}.tar.gz"
sha256="5089ceb054ca50c85837f015756a3d0f2f75cf2a98c9e5fbcbcfb8206137f76e"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --datadir=share \
        --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
