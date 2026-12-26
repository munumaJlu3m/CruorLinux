pkgname="libjpeg-turbo"
pkgver="3.2.2"
pkgrel="1"
pkgdesc="JPEG image codec with SIMD acceleration support"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/${pkgver}/libjpeg-turbo-${pkgver}.tar.gz"
sha256="6d47c2b56790451c118a7a5d6a905c7a0f0ca51ba7adeaf5321f576d95ed385a"

build() {
    rm -rf build
    local simd_opt="-DWITH_SIMD=OFF"
    if command -v nasm >/dev/null 2>&1 || command -v yasm >/dev/null 2>&1; then
        simd_opt="-DWITH_SIMD=ON"
    fi
    cmake -S . -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release \
        -DENABLE_STATIC=OFF \
        -DWITH_JPEG8=ON \
        "$simd_opt"
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
}
