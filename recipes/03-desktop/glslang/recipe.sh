pkgname="glslang"
pkgver="16.7.0"
pkgrel="1"
pkgdesc="Khronos reference GLSL/ESSL validator and SPIR-V generator"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="no"
depends="glibc gcc-libs"
makedepends="cmake ninja python"

source="glslang-${pkgver}.tar.gz::https://github.com/KhronosGroup/glslang/archive/refs/tags/${pkgver}.tar.gz"
sha256="68b6beb0d4575fdac61b0530a46a427993543124f751fd08954048b4bf6ec04e"

build() {
    rm -rf build
    cmake -S . -B build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DALLOW_EXTERNAL_SPIRV_TOOLS=OFF \
        -DBUILD_SHARED_LIBS=OFF \
        -DENABLE_CTEST=OFF \
        -DENABLE_OPT=OFF \
        -DGLSLANG_TESTS=OFF
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
