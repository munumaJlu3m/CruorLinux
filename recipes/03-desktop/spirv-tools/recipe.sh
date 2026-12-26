pkgname="spirv-tools"
pkgver="1.4.341.0"
pkgrel="1"
pkgdesc="API and commands for processing SPIR-V modules"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs"
depends_musl="musl gcc-libs"
makedepends="cmake ninja python spirv-headers"
triggers="ldconfig"

source="SPIRV-Tools-vulkan-sdk-${pkgver}.tar.gz::https://github.com/KhronosGroup/SPIRV-Tools/archive/refs/tags/vulkan-sdk-${pkgver}.tar.gz"
sha256="15bfb678138cdf9cd1480dfb952547bbb66b763a735b6d5582578572f5c2e6f9"

build() {
    rm -rf build
    cmake -S . -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON \
        -DSPIRV_WERROR=OFF \
        -DSPIRV_SKIP_TESTS=ON \
        -DSPIRV-Headers_SOURCE_DIR=/usr
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
