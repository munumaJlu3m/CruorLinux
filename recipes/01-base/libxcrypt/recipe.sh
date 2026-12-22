pkgname="libxcrypt"
pkgver="4.5.2"
pkgrel="1"
pkgdesc="Modern library for one-way hashing of passwords (replaces glibc libcrypt)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/besser82/libxcrypt/releases/download/v${pkgver}/libxcrypt-${pkgver}.tar.xz"
sha256="71513a31c01a428bccd5367a32fd95f115d6dac50fb5b60c779d5c7942aec071"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --enable-hashes=strong,glibc \
        --enable-obsolete-api=no \
        --disable-static \
        --disable-failure-tokens \
        --disable-werror
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    ./configure \
        --host=i686-cruor-linux-gnu \
        --prefix=/usr \
        --libdir=/usr/lib32 \
        --enable-hashes=strong,glibc \
        --enable-obsolete-api=no \
        --disable-static \
        --disable-failure-tokens \
        --disable-werror
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
