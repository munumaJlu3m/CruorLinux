pkgname="zlib-ng"
pkgver="2.3.3"
pkgrel="1"
pkgdesc="Optimized zlib-compatible compression library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
provides="zlib"
triggers="ldconfig"

source="https://github.com/zlib-ng/zlib-ng/archive/refs/tags/${pkgver}.tar.gz"
sha256="f9c65aa9c852eb8255b636fd9f07ce1c406f061ec19a2e7d508b318ca0c907d1"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --zlib-compat
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    ./configure --prefix=/usr --libdir=/usr/lib32 --zlib-compat
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
