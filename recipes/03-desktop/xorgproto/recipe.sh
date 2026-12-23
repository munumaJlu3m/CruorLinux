pkgname="xorgproto"
pkgver="2026.1"
pkgrel="1"
pkgdesc="X Window System unified protocol headers"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="https://www.x.org/archive/individual/proto/xorgproto-${pkgver}.tar.xz"
sha256="f9bfe4a9ed8c8ab9d2a3b0d49797f046052dadd06b7a8b45dbffaffb137e8290"

build() {
    rm -rf build
    meson setup build --prefix=/usr --datadir=/usr/share --buildtype=release
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
}
