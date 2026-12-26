pkgname="json-c"
pkgver="0.19"
pkgrel="1"
pkgdesc="JSON implementation in C"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="json-c-${pkgver}.tar.gz::https://github.com/json-c/json-c/archive/refs/tags/json-c-${pkgver}-20260322.tar.gz"
sha256="37ad0249902e301bd9052bf712e511fcc6acff4ecaad4b5900aad9ce564e26de"

build() {
    rm -rf build
    cmake -S . -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON \
        -DBUILD_STATIC_LIBS=OFF \
        -DDISABLE_WERROR=ON
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
