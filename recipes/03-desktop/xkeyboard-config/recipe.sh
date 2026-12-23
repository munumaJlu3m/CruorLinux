pkgname="xkeyboard-config"
pkgver="2.47"
pkgrel="1"
pkgdesc="X keyboard configuration database (used by xkbcommon and XWayland)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="https://www.x.org/archive/individual/data/xkeyboard-config/xkeyboard-config-${pkgver}.tar.xz"
sha256="e59984416a72d58b46a52bfec1b1361aa7d84354628227ee2783626c7a6db6b6"

build() {
    rm -rf build
    meson setup build --prefix=/usr --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
