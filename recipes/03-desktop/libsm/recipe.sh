pkgname="libsm"
pkgver="1.2.6"
pkgrel="1"
pkgdesc="X11 Session Management library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libice util-linux"
depends_musl="musl libice util-linux"
triggers="ldconfig"

source="https://www.x.org/archive/individual/lib/libSM-${pkgver}.tar.xz"
sha256="be7c0abdb15cbfd29ac62573c1c82e877f9d4047ad15321e7ea97d1e43d835be"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
