pkgname="nss"
pkgver="3.135"
pkgrel="1"
pkgdesc="Network Security Services libraries"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc nspr sqlite zlib-ng"
depends_musl="musl nspr sqlite zlib-ng"
triggers="ldconfig"

source="https://ftp.mozilla.org/pub/security/nss/releases/NSS_3_135_RTM/src/nss-${pkgver}.tar.gz"
sha256="47d7eee0f01d71180545ab3f20b55bbfafca7420ae764b2e0ef3cf5fbf93f819"

build() {
    cd nss
    make -j"$BUILD_JOBS" \
        BUILD_OPT=1 \
        USE_64=1 \
        NSS_USE_SYSTEM_SQLITE=1 \
        USE_SYSTEM_ZLIB=1 \
        ZLIB_LIBS=-lz \
        NSS_ENABLE_WERROR=0 \
        NSS_DISABLE_GTESTS=1 \
        NSPR_INCLUDE_DIR=/usr/include/nspr \
        NSPR_LIB_DIR=/usr/lib \
        USE_PTHREADS=1
}

package() {
    local dist_dir
    dist_dir="$(find dist -maxdepth 1 -type d -name 'Linux*' | head -n1)"
    install -d "$PKGDIR/usr/lib" "$PKGDIR/usr/lib/pkgconfig" "$PKGDIR/usr/include/nss" "$PKGDIR/usr/bin"
    install -m755 -t "$PKGDIR/usr/lib/" "$dist_dir"/lib/*.so
    rm -f "$PKGDIR/usr/lib/libnssckbi-testlib.so"
    for chk in "$dist_dir"/lib/*.chk; do
        [ -e "$chk" ] && install -m644 "$chk" "$PKGDIR/usr/lib/"
    done
    if [ -e "$dist_dir/lib/libcrmf.a" ]; then
        install -m644 "$dist_dir/lib/libcrmf.a" "$PKGDIR/usr/lib/"
    fi
    cp -LR dist/public/nss/. "$PKGDIR/usr/include/nss/"
    chmod -R a+rX "$PKGDIR/usr/include/nss"
    for tool in certutil modutil pk12util nss-config; do
        if [ -e "$dist_dir/bin/$tool" ]; then
            install -m755 "$dist_dir/bin/$tool" "$PKGDIR/usr/bin/"
        fi
    done

    local nspr_ver
    nspr_ver="$(pkg-config --modversion nspr 2>/dev/null || echo 4.41)"
    cat > "$PKGDIR/usr/lib/pkgconfig/nss.pc" <<EOF
prefix=/usr
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include/nss

Name: NSS
Description: Network Security Services
Version: ${pkgver}
Requires: nspr >= ${nspr_ver}
Libs: -L\${libdir} -lnss3 -lnssutil3 -lsmime3 -lssl3
Cflags: -I\${includedir}
EOF
}
