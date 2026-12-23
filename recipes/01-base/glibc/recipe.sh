pkgname="glibc"
pkgver="2.44"
pkgrel="2"
pkgdesc="GNU C Library"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="yes"
depends="filesystem"
depends_32="glibc"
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

build_32() {
    mkdir -p "$SRCDIR/build-32"
    cd "$SRCDIR/build-32"
    echo "rootsbindir=/usr/bin" > configparms
    echo "slibdir=/usr/lib32" >> configparms
    CC="${CC32:-${CC:-gcc} -m32}" \
    CXX="${CXX32:-${CXX:-g++} -m32}" \
    CFLAGS="$CFLAGS_32" \
    CXXFLAGS="$CFLAGS_32" \
    ../configure \
        --prefix=/usr \
        --host="${CRUOR_TRIPLET_32:-i686-cruor-linux-gnu}" \
        --build="$("$SRCDIR/scripts/config.guess")" \
        --libdir=/usr/lib32 \
        --libexecdir=/usr/lib32 \
        --disable-werror \
        --disable-nscd \
        --enable-kernel=5.4 \
        --enable-stack-protector=strong \
        libc_cv_slibdir=/usr/lib32 \
        libc_cv_rtlddir=/lib
    make -j"$BUILD_JOBS"
}

package_32() {
    cd "$SRCDIR/build-32"
    local tmp32="$WORKDIR/dest-32"
    rm -rf "$tmp32"
    make DESTDIR="$tmp32" install

    install -d "$PKGDIR/usr/lib32" "$PKGDIR/usr/lib" "$PKGDIR/usr/include/gnu"
    cp -a "$tmp32/usr/lib32"/. "$PKGDIR/usr/lib32/"
    if [ -d "$tmp32/lib" ]; then
        cp -a "$tmp32/lib"/* "$PKGDIR/usr/lib32/" 2>/dev/null || true
    fi
    if [ -e "$PKGDIR/usr/lib32/ld-linux.so.2" ]; then
        ln -sfn "../lib32/ld-linux.so.2" "$PKGDIR/usr/lib/ld-linux.so.2"
    fi
    cp -a "$tmp32/usr/include/gnu/stubs-32.h" "$PKGDIR/usr/include/gnu/" 2>/dev/null || true
    cp -a "$tmp32/usr/include/gnu/lib-names-32.h" "$PKGDIR/usr/include/gnu/" 2>/dev/null || true
    rm -rf "$tmp32"
}
