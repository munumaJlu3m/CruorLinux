pkgname="libxcvt"
pkgver="0.1.3"
pkgrel="1"
pkgdesc="VESA CVT standard timing modelines generation library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libxcvt-${pkgver}.tar.xz"
sha256="a929998a8767de7dfa36d6da4751cdbeef34ed630714f2f4a767b351f2442e01"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
