pkgname="libxdmcp"
pkgver="1.1.5"
pkgrel="1"
pkgdesc="X11 Display Manager Control Protocol library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc xorgproto"
depends_musl="musl xorgproto"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXdmcp-${pkgver}.tar.xz"
sha256="d8a5222828c3adab70adf69a5583f1d32eb5ece04304f7f8392b6a353aa2228c"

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
