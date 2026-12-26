pkgname="minisign"
pkgver="0.12"
pkgrel="1"
pkgdesc="Dead simple tool to sign files and verify digital signatures"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc libsodium"
depends_musl="musl libsodium"
makedepends="cmake ninja"

source="minisign-${pkgver}.tar.gz::https://github.com/jedisct1/minisign/archive/refs/tags/${pkgver}.tar.gz"
sha256="796dce1376f9bcb1a19ece729c075c47054364355fe0c0c1ebe5104d508c7db0"

build() {
    rm -rf build
    cmake -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
