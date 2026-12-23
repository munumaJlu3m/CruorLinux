pkgname="npth"
pkgver="1.8"
pkgrel="1"
pkgdesc="New GNU Portable Threads library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://gnupg.org/ftp/gcrypt/npth/npth-${pkgver}.tar.bz2"
sha256="8bd24b4f23a3065d6e5b26e98aba9ce783ea4fd781069c1b35d149694e90ca3e"

build() {
    ./configure --prefix=/usr --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
