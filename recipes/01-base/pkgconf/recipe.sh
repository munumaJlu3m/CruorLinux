pkgname="pkgconf"
pkgver="3.0.11"
pkgrel="1"
pkgdesc="Package compiler and linker metadata toolkit"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
provides="pkg-config"
triggers="ldconfig"

source="https://distfiles.ariadne.space/pkgconf/pkgconf-${pkgver}.tar.xz"
sha256="SKIP"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    ln -sfn pkgconf "$PKGDIR/usr/bin/pkg-config"
}
