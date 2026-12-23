pkgname="musl"
pkgver="1.2.6"
pkgrel="1"
pkgdesc="Lightweight, fast, standards-conformant musl C library"
pkgtype="source"
arch="x86_64"
libc_support="musl"
multilib="no"
depends=""
triggers="ldconfig"

source="https://distfiles.alpinelinux.org/distfiles/edge/musl-${pkgver}.tar.gz"
sha256="d585fd3b613c66151fc3249e8ed44f77020cb5e6c1e635a616d3f9f82460512a"

build() {
    ./configure \
        --prefix=/usr \
        --syslibdir=/usr/lib \
        --disable-gcc-wrapper
    make -j"$BUILD_JOBS"

    cat > __stack_chk_fail_local.c <<'EOF'
extern void __stack_chk_fail(void);
void __stack_chk_fail_local(void) { __stack_chk_fail(); }
EOF
    "${CC:-gcc}" -O2 -fPIC -c __stack_chk_fail_local.c -o __stack_chk_fail_local.o
    "${AR:-ar}" rcs libssp_nonshared.a __stack_chk_fail_local.o
}

package() {
    make DESTDIR="$PKGDIR" install
    install -d "$PKGDIR/usr/bin" "$PKGDIR/etc"
    ln -sfn libc.so "$PKGDIR/usr/lib/ld-musl-x86_64.so.1"
    ln -sfn ../lib/ld-musl-x86_64.so.1 "$PKGDIR/usr/bin/ldd"
    install -m644 libssp_nonshared.a "$PKGDIR/usr/lib/libssp_nonshared.a"

    cat > "$PKGDIR/etc/ld-musl-x86_64.path" <<'EOF'
/usr/lib
/usr/local/lib
EOF

    cat > "$PKGDIR/usr/bin/ldconfig" <<'EOF'
#!/bin/sh
exit 0
EOF
    chmod 0755 "$PKGDIR/usr/bin/ldconfig"
}
