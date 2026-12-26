pkgname="yajl"
pkgver="2.1.0"
pkgrel="1"
pkgdesc="Yet Another JSON Library"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc"
depends_musl="musl"
triggers="ldconfig"

source="yajl-${pkgver}.tar.gz::https://github.com/lloyd/yajl/archive/refs/tags/${pkgver}.tar.gz"
sha256="3fb73364a5a30efe615046d07e6db9d09fd2b41c763c5f7d3bfb121cd5c5ac5a"

prepare() {
    sed -i 's|GET_TARGET_PROPERTY(binPath json_reformat LOCATION)|SET(binPath "$<TARGET_FILE:json_reformat>")|' reformatter/CMakeLists.txt
    sed -i 's|GET_TARGET_PROPERTY(binPath json_verify LOCATION)|SET(binPath "$<TARGET_FILE:json_verify>")|' verify/CMakeLists.txt
}

build() {
    rm -rf build
    cmake -S . -B build -G Ninja \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_BUILD_TYPE=Release
    cmake --build build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
    rm -f "$PKGDIR"/usr/lib/libyajl_s.a
    if [ -d "$PKGDIR/usr/share/pkgconfig" ] && [ ! -e "$PKGDIR/usr/lib/pkgconfig/yajl.pc" ]; then
        install -d "$PKGDIR/usr/lib/pkgconfig"
        mv "$PKGDIR/usr/share/pkgconfig/yajl.pc" "$PKGDIR/usr/lib/pkgconfig/yajl.pc"
        rmdir "$PKGDIR/usr/share/pkgconfig" 2>/dev/null || true
    fi
}
