pkgname="elfutils"
pkgver="0.197"
pkgrel="1"
pkgdesc="ELF object file access library (libelf for Linux kernel objtool)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc zlib-ng zstd xz"
depends_musl="musl zlib-ng zstd xz argp-standalone musl-fts musl-obstack"
provides="libelf"
triggers="ldconfig"

source="https://sourceware.org/elfutils/ftp/${pkgver}/elfutils-${pkgver}.tar.bz2"
sha256="1fdf525f22dcf796d99a99ba3ea00a1f7b1ae5421bc62e8443a708920b99b904"

build() {
    local extra_libs=()
    if [ "${CRUOR_LIBC:-glibc}" = "musl" ]; then
        extra_libs+=(LIBS="-largp -lfts -lobstack")
    fi
    CFLAGS="${CFLAGS:-} -Wno-error" ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-debuginfod \
        --enable-libdebuginfod=dummy \
        "${extra_libs[@]}"
    make -j"$BUILD_JOBS" -C lib
    make -j"$BUILD_JOBS" -C libelf
}

package() {
    make -C libelf DESTDIR="$PKGDIR" install
    install -Dm644 config/libelf.pc "$PKGDIR/usr/lib/pkgconfig/libelf.pc"
    rm -f "$PKGDIR/usr/lib/libelf.a"
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32 -Wno-error" LDFLAGS="$LDFLAGS_COMMON" \
    ./configure \
        --host=i686-cruor-linux-gnu \
        --prefix=/usr \
        --libdir=/usr/lib32 \
        --disable-debuginfod \
        --enable-libdebuginfod=dummy
    make -j"$BUILD_JOBS" -C lib
    make -j"$BUILD_JOBS" -C libelf
}

package_32() {
    make -C libelf DESTDIR="$PKGDIR" install
    install -Dm644 config/libelf.pc "$PKGDIR/usr/lib32/pkgconfig/libelf.pc"
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/lib32/libelf.a"
}
