pkgname="spirv-headers"
pkgver="1.4.341.0"
pkgrel="1"
pkgdesc="SPIR-V machine-readable headers"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""
makedepends="cmake ninja"

source="SPIRV-Headers-vulkan-sdk-${pkgver}.tar.gz::https://github.com/KhronosGroup/SPIRV-Headers/archive/refs/tags/vulkan-sdk-${pkgver}.tar.gz"
sha256="cab0a654c4917e16367483296b44cdb1d614e3120c721beafcd37e3a8580486c"

build() {
    rm -rf build
    cmake -S . -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
