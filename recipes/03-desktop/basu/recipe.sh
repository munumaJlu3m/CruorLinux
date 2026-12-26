pkgname="basu"
pkgver="0.2.1"
pkgrel="1"
pkgdesc="Standalone sd-bus implementation extracted from systemd"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libcap"
depends_musl="musl libcap"
triggers="ldconfig"

source="basu-${pkgver}.tar.gz::https://git.sr.ht/~emersion/basu/archive/v${pkgver}.tar.gz"
sha256="43b327073d1ac7bc6cbc0d3dfff729348fc970dfff0551ad40e366332e990204"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dlibcap=enabled \
        -Daudit=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
