pkgname="libfontenc"
pkgver="1.1.9"
pkgrel="1"
pkgdesc="X11 font encoding library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng xorgproto"
depends_musl="musl zlib-ng xorgproto"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libfontenc-${pkgver}.tar.xz"
sha256="9d8392705cb10803d5fe1d27d236cbab3f664e26841ce01916bbbe430cf273e2"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static --with-encodingsdir=/usr/share/fonts/encodings
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
