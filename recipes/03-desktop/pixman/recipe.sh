pkgname="pixman"
pkgver="0.46.4"
pkgrel="1"
pkgdesc="Low-level pixel manipulation library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://cairographics.org/releases/pixman-${pkgver}.tar.gz"
sha256="d09c44ebc3bd5bee7021c79f922fe8fb2fb57f7320f55e97ff9914d2346a591c"

build() {
    rm -rf build
    meson setup build --prefix=/usr --libdir=lib --buildtype=release -Dtests=disabled -Ddemos=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}

build_32() {
    rm -rf build32
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    meson setup build32 --prefix=/usr --libdir=lib32 --buildtype=release -Dtests=disabled -Ddemos=disabled
    meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include"
}
