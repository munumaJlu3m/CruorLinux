pkgname="openssl"
pkgver="3.5.10"
pkgrel="1"
pkgdesc="TLS/SSL and cryptography toolkit (LTS 3.5 ABI)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/openssl/openssl/releases/download/openssl-${pkgver}/openssl-${pkgver}.tar.gz"
sha256="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03"

build() {
    ./Configure linux-x86_64 \
        --prefix=/usr \
        --openssldir=/etc/ssl \
        --libdir=lib \
        shared zlib-dynamic \
        $CFLAGS $LDFLAGS
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" MANSUFFIX=ssl install_sw install_ssldirs
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    setarch i386 ./Configure linux-elf \
        --prefix=/usr \
        --openssldir=/etc/ssl \
        --libdir=lib32 \
        shared zlib-dynamic \
        $CFLAGS_32 $LDFLAGS_COMMON
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install_sw
    rm -rf "$PKGDIR/usr/bin" "$PKGDIR/usr/include" "$PKGDIR/etc"
}
