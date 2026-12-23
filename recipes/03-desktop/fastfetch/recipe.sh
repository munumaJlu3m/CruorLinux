pkgname="fastfetch"
pkgver="2.73.1"
pkgrel="1"
pkgdesc="Fast, minimalist system information tool in C"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng"
depends_musl="musl zlib-ng"
makedepends="cmake ninja python"

source="fastfetch-${pkgver}.tar.gz::https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/${pkgver}.tar.gz"
sha256="56c00419319b5d5ea33c927da7977c08fcbf52e4a330d83cbd146d653482d71e"

build() {
    rm -rf build
    local musl_flag="OFF"
    [ "${CRUOR_LIBC:-glibc}" = "musl" ] && musl_flag="ON"
    cmake -S . -B build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DIS_MUSL="$musl_flag" \
        -DENABLE_LTO=OFF \
        -DBUILD_FLASHFETCH=OFF \
        -DENABLE_IMAGE_LOGO=OFF \
        -DENABLE_IMAGEMAGICK6=OFF \
        -DENABLE_IMAGEMAGICK7=OFF \
        -DENABLE_CHAFA=OFF \
        -DENABLE_DCONF=OFF \
        -DENABLE_EET=OFF \
        -DENABLE_SQLITE3=OFF \
        -DENABLE_RPM=OFF \
        -DENABLE_OPENCL=OFF \
        -DENABLE_LIBZFS=OFF \
        -DENABLE_VDPAU=OFF \
        -DENABLE_VADRM=OFF \
        -DENABLE_VAX11=OFF \
        -DENABLE_LUA=OFF \
        -DINSTALL_LICENSE=OFF
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
    rm -rf "$PKGDIR/usr/share/zsh" "$PKGDIR/usr/share/fish" "$PKGDIR/usr/share/man"
}
