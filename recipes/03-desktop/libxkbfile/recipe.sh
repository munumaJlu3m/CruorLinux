pkgname="libxkbfile"
pkgver="1.2.0"
pkgrel="1"
pkgdesc="X11 keyboard file manipulation library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libx11"
depends_musl="musl libx11"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libxkbfile-${pkgver}.tar.xz"
sha256="7f71884e5faf56fb0e823f3848599cf9b5a9afce51c90982baeb64f635233ebf"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
