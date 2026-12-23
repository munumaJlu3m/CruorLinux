pkgname="libxrandr"
pkgver="1.5.5"
pkgrel="1"
pkgdesc="X11 RandR extension library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc libx11 libxext libxrender"
depends_musl="musl libx11 libxext libxrender"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libXrandr-${pkgver}.tar.xz"
sha256="72b922c2e765434e9e9f0960148070bd4504b288263e2868a4ccce1b7cf2767a"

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
