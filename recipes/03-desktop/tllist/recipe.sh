pkgname="tllist"
pkgver="1.1.0"
pkgrel="1"
pkgdesc="C header-only typed linked list (required by fcft and foot)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="tllist-${pkgver}.tar.gz::https://codeberg.org/dnkl/tllist/archive/${pkgver}.tar.gz"
sha256="0e7b7094a02550dd80b7243bcffc3671550b0f1d8ba625e4dff52517827d5d23"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
