pkgname="eudev"
pkgver="3.3.2"
pkgrel="1"
pkgdesc="Standalone dynamic device manager (udev fork without systemd)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc kmod util-linux"
depends_musl="musl kmod util-linux"
provides="udev libudev"
triggers="ldconfig"

source="https://github.com/eudev-project/eudev/releases/download/v${pkgver}/eudev-${pkgver}.tar.gz"
sha256="ccd413076d331ca0e59a33e6f0e1613fba117af7d8a27d34530e88825ba24579"

build() {
    ./configure \
        --prefix=/usr \
        --bindir=/usr/bin \
        --sbindir=/usr/bin \
        --libdir=/usr/lib \
        --with-rootprefix=/usr \
        --with-rootlibdir=/usr/lib \
        --sysconfdir=/etc \
        --disable-manpages \
        --disable-static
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
        --disable-programs \
        --disable-manpages \
        --disable-static
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/etc" "$PKGDIR/usr/bin"
}
