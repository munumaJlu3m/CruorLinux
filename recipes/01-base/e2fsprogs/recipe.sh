pkgname="e2fsprogs"
pkgver="1.47.4"
pkgrel="1"
pkgdesc="Ext2/3/4 utilities and libe2p/libext2fs libraries"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc util-linux"
depends_musl="musl util-linux"
triggers="ldconfig"

source="https://mirrors.edge.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v${pkgver}/e2fsprogs-${pkgver}.tar.xz"
sha256="fd5bf388cbdbe006a3d3b318d983b2948382440acc85a87f1e7d108653e8db0b"

build() {
    rm -rf build
    mkdir build
    cd build
    ../configure \
        --prefix=/usr \
        --bindir=/usr/bin \
        --sbindir=/usr/bin \
        --sysconfdir=/etc \
        --enable-elf-shlibs \
        --disable-libblkid \
        --disable-libuuid \
        --disable-uuidd \
        --disable-fsck \
        --disable-e2initrd-helper
    make -j"$BUILD_JOBS"
}

package() {
    cd build
    make DESTDIR="$PKGDIR" install install-libs
    chmod -R u+w "$PKGDIR/usr/lib"
    rm -rf "$PKGDIR/usr/share/man" "$PKGDIR/usr/share/info" "$PKGDIR/usr/share/locale"
}
