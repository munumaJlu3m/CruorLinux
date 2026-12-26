pkgname="llvm"
pkgver="21.1.8"
pkgrel="1"
pkgdesc="LLVM compiler infrastructure and Clang C/C++ toolchain"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc gcc-libs zlib-ng zstd libffi llvm-libs"
depends_musl="musl gcc-libs zlib-ng zstd libffi llvm-libs"
subpackages="llvm-libs"
subpkg_llvm_libs_desc="LLVM runtime shared libraries"
subpkg_llvm_libs_depends="glibc gcc-libs zlib-ng zstd libffi"
subpkg_llvm_libs_depends_musl="musl gcc-libs zlib-ng zstd libffi"
subpkg_llvm_libs_triggers="ldconfig"
makedepends="cmake ninja python"
triggers="ldconfig"

source="https://github.com/llvm/llvm-project/releases/download/llvmorg-${pkgver}/llvm-project-${pkgver}.src.tar.xz"
sha256="4633a23617fa31a3ea51242586ea7fb1da7140e426bd62fc164261fe036aa142"

build() {
    rm -rf build
    cmake -S llvm -B build -G Ninja \
        -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_BUILD_TYPE=Release \
        -DLLVM_LIBDIR_SUFFIX="" \
        -DLLVM_TARGETS_TO_BUILD="X86;AMDGPU" \
        -DLLVM_ENABLE_PROJECTS="clang" \
        -DLLVM_BUILD_LLVM_DYLIB=ON \
        -DLLVM_LINK_LLVM_DYLIB=ON \
        -DCLANG_LINK_CLANG_DYLIB=ON \
        -DLLVM_ENABLE_RTTI=ON \
        -DLLVM_ENABLE_FFI=ON \
        -DLLVM_ENABLE_ZSTD=ON \
        -DLLVM_ENABLE_LIBXML2=OFF \
        -DLLVM_ENABLE_TERMINFO=OFF \
        -DLLVM_INCLUDE_TESTS=OFF \
        -DLLVM_INCLUDE_EXAMPLES=OFF \
        -DLLVM_INCLUDE_BENCHMARKS=OFF \
        -DLLVM_INCLUDE_DOCS=OFF \
        -DLLVM_ENABLE_BINDINGS=OFF \
        -DCLANG_ENABLE_ARCMT=OFF \
        -DCLANG_ENABLE_STATIC_ANALYZER=OFF \
        -DLLVM_PARALLEL_LINK_JOBS=1 \
        -DCMAKE_C_FLAGS="-O2 -pipe -march=x86-64-v2 -g0" \
        -DCMAKE_CXX_FLAGS="-O2 -pipe -march=x86-64-v2 -g0"
    local jobs="$BUILD_JOBS"
    [ "$jobs" -gt 4 ] && jobs=4
    cmake --build build -j"$jobs"
}

package() {
    DESTDIR="$PKGDIR" cmake --install build
    find "$PKGDIR/usr/bin" -type f -exec strip --strip-unneeded {} + 2>/dev/null || true
    find "$PKGDIR/usr/lib" -maxdepth 1 -type f -name '*.so*' -exec strip --strip-unneeded {} + 2>/dev/null || true
    find "$PKGDIR/usr/lib" -type f -name '*.a' -exec strip --strip-debug {} + 2>/dev/null || true

    rm -rf "$WORKDIR/split-llvm-libs"
    mkdir -p "$WORKDIR/split-llvm-libs/usr/lib"
    mv "$PKGDIR/usr/lib"/libLLVM*.so* "$WORKDIR/split-llvm-libs/usr/lib/"
}

package_llvm_libs() {
    cp -a "$WORKDIR/split-llvm-libs"/. "$PKGDIR/"
}
