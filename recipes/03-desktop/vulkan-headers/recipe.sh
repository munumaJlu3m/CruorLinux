pkgname="vulkan-headers"
pkgver="1.4.370.0"
pkgrel="1"
pkgdesc="Vulkan C/C++ header files and API registry"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends=""
depends_musl=""

source="Vulkan-Headers-vulkan-sdk-${pkgver}.tar.gz::https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/vulkan-sdk-${pkgver}.tar.gz"
sha256="e5c30210ffe513138552c12f5e3cc98224c9982df6ed93a4b7c76e7a8524ac1e"

build() {
    cmake -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
