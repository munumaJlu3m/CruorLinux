pkgname="libinput"
pkgver="1.33.1"
pkgrel="1"
pkgdesc="Input device handling library for Wayland compositors"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs eudev mtdev libevdev"
depends_musl="musl gcc-libs eudev mtdev libevdev"
triggers="ldconfig"

source="https://gitlab.freedesktop.org/libinput/libinput/-/archive/${pkgver}/libinput-${pkgver}.tar.gz"
sha256="53639c9cfb7b7d8f61fa9e8e15b741eae8d224e3b819d7aa9ebfd6efda1fec98"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Ddebug-gui=false \
        -Dtests=false \
        -Ddocumentation=false \
        -Dlibwacom=false \
        -Dlua-plugins=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
