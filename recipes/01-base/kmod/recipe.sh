pkgname="kmod"
pkgver="34.4"
pkgrel="1"
pkgdesc="Linux kernel module management tools and library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zstd zlib-ng"
depends_musl="musl zstd zlib-ng"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/utils/kernel/kmod/kmod-${pkgver}.tar.xz"
sha256="4c7942dda4793d08f975270322db582c9701438afd4d76ed9e6e7cf4094cb967"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --sysconfdir=/etc \
        --with-openssl \
        --with-zlib \
        --with-zstd \
        --disable-manpages
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/sbin"
    install -d "$PKGDIR/usr/bin"
    for tool in depmod insmod lsmod modinfo modprobe rmmod; do
        ln -sfn kmod "$PKGDIR/usr/bin/$tool"
    done
}
