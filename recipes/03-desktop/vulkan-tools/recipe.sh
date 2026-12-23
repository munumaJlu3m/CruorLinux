pkgname="vulkan-tools"
pkgver="1.4.370.0"
pkgrel="1"
pkgdesc="Official Khronos Vulkan tools (vulkaninfo, vkcube)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs vulkan-loader wayland libx11 libxcb"
depends_musl="musl gcc-libs vulkan-loader wayland libx11 libxcb"

source="Vulkan-Tools-${pkgver}.tar.gz::https://github.com/KhronosGroup/Vulkan-Tools/archive/refs/tags/vulkan-sdk-${pkgver}.tar.gz"
sha256="1fd217d1a7adc4dd224840bd4c606bd8d8423771ce98f7d6288baba2419fccc7"

build() {
    rm -rf build
    cmake -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_CUBE=ON \
        -DBUILD_VULKANINFO=ON \
        -DBUILD_ICD=OFF \
        -DBUILD_WERROR=OFF
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
