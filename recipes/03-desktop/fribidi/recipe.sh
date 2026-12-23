pkgname="fribidi"
pkgver="1.0.18"
pkgrel="1"
pkgdesc="Free Implementation of the Unicode Bidirectional Algorithm"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/fribidi/fribidi/releases/download/v${pkgver}/fribidi-${pkgver}.tar.xz"
sha256="1de5e8073d035388b71d0b2d452b1da1f8caeea8a7702997b401fe1b6250727f"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release -Ddocs=false -Dtests=false
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
