pkgname="alsa-lib"
pkgver="1.2.16.1"
pkgrel="1"
pkgdesc="Advanced Linux Sound Architecture userspace library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://www.alsa-project.org/files/pub/lib/alsa-lib-${pkgver}.tar.bz2"
sha256="f740db7f488255944ffd4428416ee3390a96742856916433df468c281436480e"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --without-debug --disable-python
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}

build_32() {
    make distclean >/dev/null 2>&1 || true
    CC="${CC:-gcc} -m32" CFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    ./configure --host=i686-cruor-linux-gnu --prefix=/usr --libdir=/usr/lib32 --without-debug --disable-python
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/bin" "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
