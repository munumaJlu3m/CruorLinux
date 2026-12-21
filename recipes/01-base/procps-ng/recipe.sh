pkgname="procps-ng"
pkgver="4.0.8"
pkgrel="1"
pkgdesc="Process and memory monitoring tools (ps, free, top, sysctl, pgrep)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc ncurses"
depends_musl="musl ncurses"
triggers="ldconfig"

source="https://downloads.sourceforge.net/project/procps-ng/Production/procps-ng-${pkgver}.tar.xz"
sha256="a809a371a568a35d7d827ab585061e0cea344b2967c3af864cfd3d3ba3c2d0b3"

build() {
    ./configure \
        --prefix=/usr \
        --libdir=/usr/lib \
        --disable-static \
        --disable-kill
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
