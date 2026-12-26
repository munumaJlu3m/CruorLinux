pkgname="fastfetch"
pkgver="2.73.1"
pkgrel="2"
pkgdesc="Fast, minimalist system information tool in C (with cruor-pkg support)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc zlib-ng"
depends_musl="musl zlib-ng"
makedepends="cmake ninja python"

source="fastfetch-${pkgver}.tar.gz::https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/${pkgver}.tar.gz"
sha256="56c00419319b5d5ea33c927da7977c08fcbf52e4a330d83cbd146d653482d71e"

prepare() {
    # Teach fastfetch native package counter to count /var/db/cruor/installed
    python3 - <<'PY'
p1 = "src/detection/packages/packages_linux.c"
t1 = open(p1, encoding="utf-8").read()
old1 = 'packageCounts->kiss += getNumElements(baseDir, "/var/db/kiss/installed", true);'
new1 = 'packageCounts->kiss += getNumElements(baseDir, "/var/db/kiss/installed", true) + getNumElements(baseDir, "/var/db/cruor/installed", true);'
assert old1 in t1
open(p1, "w", encoding="utf-8").write(t1.replace(old1, new1, 1))

p2 = "src/modules/packages/packages.c"
t2 = open(p2, encoding="utf-8").read()
old2 = 'FF_PRINT_PACKAGE(kiss)'
new2 = 'FF_PRINT_PACKAGE_NAME(kiss, "cruor-pkg")'
assert old2 in t2
open(p2, "w", encoding="utf-8").write(t2.replace(old2, new2, 1))
PY
}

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
