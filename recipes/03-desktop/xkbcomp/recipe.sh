pkgname="xkbcomp"
pkgver="1.5.0"
pkgrel="1"
pkgdesc="XKB keyboard description compiler (required at runtime by XWayland)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libx11 libxkbfile"
depends_musl="musl libx11 libxkbfile"

source="https://www.x.org/archive/individual/app/xkbcomp-${pkgver}.tar.xz"
sha256="2ac31f26600776db6d9cd79b3fcd272263faebac7eb85fb2f33c7141b8486060"

build() {
    ./configure --prefix=/usr
    make -j"$BUILD_JOBS"
}

package() {
    make DESTDIR="$PKGDIR" install
}
