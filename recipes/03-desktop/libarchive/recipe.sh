pkgname="libarchive"
pkgver="3.8.12"
pkgrel="1"
pkgdesc="Multi-format archive and compression library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng bzip2 xz zstd openssl expat"
depends_musl="musl zlib-ng bzip2 xz zstd openssl expat"
triggers="ldconfig"

source="https://github.com/libarchive/libarchive/releases/download/v${pkgver}/libarchive-${pkgver}.tar.gz"
sha256="6f7a14d9988277aa115ef9b6c83a4aaae8e0ff0aa5861ed1e743dbd81f4d7454"

build() {
    ./configure \
        --prefix=/usr \
        --disable-static \
        --without-xml2 \
        --without-nettle \
        --without-lzo2 \
        --disable-bsdcat \
        --disable-bsdcpio
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    rm -rf "$PKGDIR/usr/share/man"
}
