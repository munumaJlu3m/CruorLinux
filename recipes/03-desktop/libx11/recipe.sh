pkgname="libx11"
pkgver="1.8.14"
pkgrel="1"
pkgdesc="X11 client-side library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libxcb xtrans xorgproto"
depends_musl="musl libxcb xtrans xorgproto"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libX11-${pkgver}.tar.xz"
sha256="bbc78c46217174655c2b32b138ad119f3ac15f50808b4d0b3a2677a4b1afc950"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig:/usr/share/pkgconfig" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
