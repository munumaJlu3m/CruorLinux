pkgname="libdisplay-info"
pkgver="0.3.0"
pkgrel="1"
pkgdesc="EDID and DisplayID library (required by wlroots)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc hwdata"
depends_musl="musl hwdata"
triggers="ldconfig"

source="https://gitlab.freedesktop.org/emersion/libdisplay-info/-/releases/${pkgver}/downloads/libdisplay-info-${pkgver}.tar.xz"
sha256="6ae77cd937f9cf7d1321d35c116062c4911e8447010a6a713ac4286f7a9d5987"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
