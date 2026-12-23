pkgname="libxi"
pkgver="1.8.4"
pkgrel="1"
pkgdesc="X11 Input extension library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libx11 libxext libxfixes"
depends_musl="musl libx11 libxext libxfixes"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXi-${pkgver}.tar.xz"
sha256="ddd6057b89a91903bc2f884d55c8467440906945e482c36547260dff28661afc"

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
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
