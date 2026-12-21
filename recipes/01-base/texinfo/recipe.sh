pkgname="texinfo"
pkgver="7.3"
pkgrel="1"
pkgdesc="GNU documentation system (makeinfo)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc perl"
depends_musl="musl perl"

source="https://mirrors.kernel.org/gnu/texinfo/texinfo-${pkgver}.tar.xz"
sha256="51f74eb0f51cfa9873b85264dfdd5d46e8957ec95b88f0fb762f63d9e164c72e"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
