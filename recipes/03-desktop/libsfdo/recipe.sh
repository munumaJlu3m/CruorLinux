pkgname="libsfdo"
pkgver="0.1.4"
pkgrel="1"
pkgdesc="Freedesktop specifications library in C (required by labwc)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="libsfdo-${pkgver}.tar.gz::https://gitlab.freedesktop.org/vyivel/libsfdo/-/archive/v${pkgver}/libsfdo-v${pkgver}.tar.gz"
sha256="9d74a9bff1f872e38ab662d8e2b5f6ecd404d7f82f84e9c324013f856688fa2d"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release -Dexamples=false -Dtests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
