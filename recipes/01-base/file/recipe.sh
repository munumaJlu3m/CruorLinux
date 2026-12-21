pkgname="file"
pkgver="5.48"
pkgrel="1"
pkgdesc="File type identification utility and libmagic"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng xz zstd"
depends_musl="musl zlib-ng xz zstd"
triggers="ldconfig"

source="https://astron.com/pub/file/file-${pkgver}.tar.gz"
sha256="ed14656883b23a364b4057c05595d93252da9bc473d30106519519d0da141283"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
