pkgname="wayland-protocols"
pkgver="1.50"
pkgrel="1"
pkgdesc="Specifications of extended Wayland protocols"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/${pkgver}/downloads/wayland-protocols-${pkgver}.tar.xz"
sha256="4460c20cfcf68b994a5ee206ed15fc19ad312f16c96075186e83b0e3f4aa48a5"

build() {
    rm -rf build
    meson setup build --prefix=/usr --buildtype=release -Dtests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
