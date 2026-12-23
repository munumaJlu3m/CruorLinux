pkgname="libxfont2"
pkgver="2.0.10"
pkgrel="1"
pkgdesc="X11 font rasterization library (used by XWayland)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng freetype libfontenc xtrans"
depends_musl="musl zlib-ng freetype libfontenc xtrans"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXfont2-${pkgver}.tar.xz"
sha256="cef1f4ad9cd69f439bb1ac484bdc8f9d7f8e70215b92d8ca86b96e31513e5f9c"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static --disable-devel-docs
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
