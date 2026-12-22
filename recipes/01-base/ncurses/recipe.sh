pkgname="ncurses"
pkgver="6.6"
pkgrel="1"
pkgdesc="System V Release 4.0 curses emulation library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc gcc-libs"
depends_musl="musl gcc-libs"
triggers="ldconfig"

source="https://mirrors.kernel.org/gnu/ncurses/ncurses-${pkgver}.tar.gz"
sha256="355b4cbbed880b0381a04c46617b7656e362585d52e9cf84a67e2009b749ff11"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --mandir=/usr/share/man \
        --with-shared \
        --without-debug \
        --without-normal \
        --with-cxx-shared \
        --enable-pc-files \
        --with-pkg-config-libdir=/usr/lib/pkgconfig \
        --enable-widec
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    install -d "$PKGDIR/usr/lib/pkgconfig"
    for lib in ncurses form panel menu; do
        ln -sf "lib${lib}w.so" "$PKGDIR/usr/lib/lib${lib}.so"
        ln -sf "${lib}w.pc" "$PKGDIR/usr/lib/pkgconfig/${lib}.pc"
    done
    ln -sf libncursesw.so "$PKGDIR/usr/lib/libcurses.so"
    ln -sf ncursesw "$PKGDIR/usr/include/ncurses"
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CXX="${CXX:-g++} -m32" CFLAGS="$CFLAGS_32" CXXFLAGS="$CXXFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    ./configure \
        --host=i686-cruor-linux-gnu \
        --prefix=/usr \
        --libdir=/usr/lib32 \
        --with-shared \
        --without-debug \
        --without-normal \
        --with-cxx-shared \
        --enable-pc-files \
        --with-pkg-config-libdir=/usr/lib32/pkgconfig \
        --enable-widec
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install.libs
    for lib in ncurses form panel menu; do
        ln -sf "lib${lib}w.so" "$PKGDIR/usr/lib32/lib${lib}.so"
    done
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/usr/bin"
}
