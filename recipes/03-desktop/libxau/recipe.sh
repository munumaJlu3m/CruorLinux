pkgname="libxau"
pkgver="1.0.12"
pkgrel="1"
pkgdesc="X11 authorisation library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc xorgproto"
depends_musl="musl xorgproto"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXau-${pkgver}.tar.xz"
sha256="74d0e4dfa3d39ad8939e99bda37f5967aba528211076828464d2777d477fc0fb"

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
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
