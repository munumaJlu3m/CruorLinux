pkgname="tar"
pkgver="1.35"
pkgrel="1"
pkgdesc="GNU tape archiver"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zstd xz gzip"
depends_musl="musl zstd xz gzip"

source="https://mirrors.kernel.org/gnu/tar/tar-${pkgver}.tar.xz"
sha256="4d62ff37342ec7aed748535323930c7cf94acf71c3591882b26a7ea50f3edc16"

build() {
    FORCE_UNSAFE_CONFIGURE=1 CFLAGS="${CFLAGS} -std=gnu17" ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
