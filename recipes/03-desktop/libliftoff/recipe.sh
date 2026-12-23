pkgname="libliftoff"
pkgver="0.5.0"
pkgrel="1"
pkgdesc="Lightweight KMS plane library (optional acceleration for wlroots)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libdrm"
depends_musl="musl libdrm"
triggers="ldconfig"

source="libliftoff-${pkgver}.tar.gz::https://gitlab.freedesktop.org/emersion/libliftoff/-/archive/v${pkgver}/libliftoff-v${pkgver}.tar.gz"
sha256="3309218c3137a70faada653690802b514e4e46d9b38e7d9d5948ffcc4831f3b1"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
