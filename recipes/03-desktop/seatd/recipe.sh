pkgname="seatd"
pkgver="0.9.3"
pkgrel="1"
pkgdesc="Minimal seat management daemon and universal seat library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="seatd-${pkgver}.tar.gz::https://git.sr.ht/~kennylevinsen/seatd/archive/${pkgver}.tar.gz"
sha256="302564d54d8e28191fadfd734f2675ecb0c9e0615a58011b89ef15dfa4dbaa96"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dlibseat-logind=disabled \
        -Dlibseat-seatd=enabled \
        -Dserver=enabled \
        -Dexamples=disabled \
        -Dman-pages=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
