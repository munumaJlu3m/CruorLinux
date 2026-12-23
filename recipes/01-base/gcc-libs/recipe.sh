pkgname="gcc-libs"
pkgver="16.2.0"
pkgrel="2"
pkgdesc="GCC runtime shared libraries (libgcc_s, libstdc++)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source=""
sha256=""

package() {
    install -d "$PKGDIR/usr/lib"
    cp -a /usr/lib/libgcc_s.so.1 "$PKGDIR/usr/lib/"
    cp -a /usr/lib/libstdc++.so.6* "$PKGDIR/usr/lib/"
    rm -f "$PKGDIR/usr/lib/"*-gdb.py
    strip --strip-unneeded "$PKGDIR/usr/lib/libgcc_s.so.1" "$PKGDIR/usr/lib/libstdc++.so.6."*
}

package_32() {
    if [ -f /usr/lib32/libgcc_s.so.1 ] && ls /usr/lib32/libstdc++.so.6* >/dev/null 2>&1; then
        install -d "$PKGDIR/usr/lib32"
        cp -a /usr/lib32/libgcc_s.so.1 "$PKGDIR/usr/lib32/"
        cp -a /usr/lib32/libstdc++.so.6* "$PKGDIR/usr/lib32/"
        rm -f "$PKGDIR/usr/lib32/"*-gdb.py
        strip --strip-unneeded "$PKGDIR/usr/lib32/libgcc_s.so.1" "$PKGDIR/usr/lib32/libstdc++.so.6."*
    fi
}
