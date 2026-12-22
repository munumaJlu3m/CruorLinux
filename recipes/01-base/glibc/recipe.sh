pkgname="glibc"
pkgver="2.44"
pkgrel="1"
pkgdesc="GNU C Library"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="filesystem"
triggers="ldconfig"

source="https://mirrors.kernel.org/gnu/glibc/glibc-${pkgver}.tar.xz"
sha256="37f600f2bef3c5e8300147059568b2a2e40a7ad6ccc65ce942556d49429cc667"

build() {
    mkdir -p "$SRCDIR/build-64"
    cd "$SRCDIR/build-64"
    echo "rootsbindir=/usr/bin" > configparms
    ../configure \
        --prefix=/usr \
        --disable-werror \
        --disable-nscd \
        --enable-kernel=5.4 \
        --enable-stack-protector=strong \
        libc_cv_slibdir=/usr/lib
    make -j"$BUILD_JOBS"
}

package() {
    cd "$SRCDIR/build-64"
    make DESTDIR="$PKGDIR" install
    # Генерируем встроенную базовую локаль C.UTF-8 (и en_US.UTF-8) без раздувания образа
    install -d "$PKGDIR/usr/lib/locale"
    if command -v localedef >/dev/null 2>&1; then
        I18NPATH="$SRCDIR/localedata" GCONV_PATH="$SRCDIR/build-64/iconvdata" \
            localedef --prefix="$PKGDIR" -i C -f UTF-8 C.UTF-8 || true
    fi
    if [ -d "$PKGDIR/lib64" ]; then
        install -d "$PKGDIR/usr/lib"
        mv "$PKGDIR/lib64"/* "$PKGDIR/usr/lib/" 2>/dev/null || true
        rmdir "$PKGDIR/lib64" 2>/dev/null || true
    fi
    sed '/RTLDLIST=/s@/usr@@g' -i "$PKGDIR/usr/bin/ldd" || true
    rm -f "$PKGDIR/etc/ld.so.cache"
}
