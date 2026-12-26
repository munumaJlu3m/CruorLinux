pkgname="spirv-llvm-translator"
pkgver="21.1.0"
pkgrel="1"
pkgdesc="Bi-directional translator between SPIR-V and LLVM IR"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs llvm spirv-tools"
depends_musl="musl gcc-libs llvm spirv-tools"
makedepends="cmake ninja spirv-headers"
triggers="ldconfig"

source=(
    "SPIRV-LLVM-Translator-${pkgver}.tar.gz::https://github.com/KhronosGroup/SPIRV-LLVM-Translator/archive/refs/tags/v${pkgver}.tar.gz"
    "SPIRV-Headers-vulkan-sdk-1.4.341.0.tar.gz::https://github.com/KhronosGroup/SPIRV-Headers/archive/refs/tags/vulkan-sdk-1.4.341.0.tar.gz"
)
sha256=(
    "4f7019a06c731daebbc18080db338964002493ead4cfb440fef95d120c50a170"
    "cab0a654c4917e16367483296b44cdb1d614e3120c721beafcd37e3a8580486c"
)

build() {
    local hdr_dir="$WORKDIR/src/SPIRV-Headers-vulkan-sdk-1.4.341.0"
    rm -rf build
    cmake -S "SPIRV-LLVM-Translator-${pkgver}" -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=ON \
        -DLLVM_SPIRV_BUILD_EXTERNAL=YES \
        -DLLVM_SPIRV_INCLUDE_TESTS=OFF \
        -DLLVM_EXTERNAL_SPIRV_HEADERS_SOURCE_DIR="$hdr_dir"
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
