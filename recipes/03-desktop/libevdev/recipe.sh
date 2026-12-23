pkgname="libevdev"
pkgver="1.14.0"
pkgrel="1"
pkgdesc="Wrapper library for evdev kernel input devices"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://www.freedesktop.org/software/libevdev/libevdev-${pkgver}.tar.xz"
sha256="5a0966c7110648665983848bad696c7acba614a2160d2865d535397101007332"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release -Dtests=disabled -Ddocumentation=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
