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
sha256="d0cd841bc8e55b9da888106c00dc256d05b7d1d8e5a46f4be4eb4c5125bd2dc4"

build() {
    ./configure --prefix=/usr --libdir=/usr/lib --disable-static
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
    ln -sfn pkgconf "$PKGDIR/usr/bin/pkg-config"
}
