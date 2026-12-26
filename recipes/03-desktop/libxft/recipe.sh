pkgname="libxft"
pkgver="2.3.9"
pkgrel="1"
pkgdesc="FreeType-based font drawing library for X11"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc fontconfig freetype libxrender libx11"
depends_musl="musl fontconfig freetype libxrender libx11"
triggers="ldconfig"

source="https://www.x.org/releases/individual/lib/libXft-${pkgver}.tar.xz"
sha256="60a25b78945ed6932635b3bb1899a517d31df7456e69867ffba27f89ff3976f5"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
