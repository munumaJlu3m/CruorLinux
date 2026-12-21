pkgname="btrfs-progs"
pkgver="7.3"
pkgrel="1"
pkgdesc="Btrfs filesystem utilities"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc util-linux zlib-ng zstd eudev openssl"
depends_musl="musl util-linux zlib-ng zstd eudev openssl"
triggers="ldconfig"

source="https://cdn.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v${pkgver}.tar.xz"
sha256="d37b63403d25fe025704c758e6a3da0979ae50c30c5f02aa78e4410e7b346e3a"

build() {
    ./configure \
        --prefix=/usr \
        --bindir=/usr/bin \
        --libdir=/usr/lib \
        --disable-documentation \
        --disable-convert \
        --disable-lzo \
        --disable-python \
        --with-crypto=openssl
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
