pkgname="vulkan-loader"
pkgver="1.4.370.0"
pkgrel="1"
pkgdesc="Official Khronos Vulkan ICD Loader"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="yes"
depends="glibc wayland libx11 libxrandr"
depends_musl="musl wayland libx11 libxrandr"
triggers="ldconfig"

source="Vulkan-Loader-vulkan-sdk-${pkgver}.tar.gz::https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/vulkan-sdk-${pkgver}.tar.gz"
sha256="9cee8f35624609197e5d9893867bd49b6be2c527099925bf782c916883abaff3"

build() {
    cmake -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DVULKAN_HEADERS_INSTALL_DIR=/usr \
        -DBUILD_WSI_XCB_SUPPORT=ON \
        -DBUILD_WSI_XLIB_SUPPORT=ON \
        -DBUILD_WSI_WAYLAND_SUPPORT=ON \
        -DBUILD_TESTS=OFF
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}

build_32() {
    CFLAGS="$CFLAGS_32" CXXFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    CC="${CC:-gcc} -m32" CXX="${CXX:-g++} -m32" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    cmake -B build32 -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib32 \
        -DCMAKE_BUILD_TYPE=Release \
        -DVULKAN_HEADERS_INSTALL_DIR=/usr \
        -DBUILD_WSI_XCB_SUPPORT=ON \
        -DBUILD_WSI_XLIB_SUPPORT=ON \
        -DBUILD_WSI_WAYLAND_SUPPORT=ON \
        -DBUILD_TESTS=OFF
    cmake --build build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" cmake --install build32
    rm -rf "$PKGDIR/usr/include"
}
