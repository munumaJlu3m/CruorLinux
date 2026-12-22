pkgname="util-linux"
pkgver="2.42.4"
pkgrel="1"
pkgdesc="Miscellaneous system utilities (mount, agetty, zramctl, blkid, fdisk)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc zlib-ng"
depends_musl="musl zlib-ng"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/utils/util-linux/v2.42/util-linux-${pkgver}.tar.xz"
sha256="fbd62a100ab7bb8746ba0661255c3c48185b1e9021507c624da01fbc696330ec"

build() {
    ./configure \
        --prefix=/usr \
        --bindir=/usr/bin \
        --sbindir=/usr/bin \
        --libdir=/usr/lib \
        --runstatedir=/run \
        --disable-chfn-chsh \
        --disable-login \
        --disable-nologin \
        --disable-su \
        --disable-setpriv \
        --disable-runuser \
        --disable-pylibmount \
        --disable-static \
        --disable-makeinstall-chown \
        --without-python \
        --without-systemd \
        --without-systemdsystemunitdir \
        ADJTIME_PATH=/var/lib/hwclock/adjtime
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
        --disable-all-programs \
        --enable-libuuid \
        --enable-libblkid \
        --enable-libmount \
        --disable-static \
        --without-python \
        --without-systemd
    make -j"$BUILD_JOBS"
}

package_32() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share" "$PKGDIR/usr/bin"
}
