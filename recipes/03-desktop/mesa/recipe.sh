pkgname="mesa"
pkgver="26.3.2"
pkgrel="4"
pkgdesc="Open-source OpenGL/EGL/GBM/Vulkan drivers (Intel Iris/ANV, AMD RadeonSI/RADV, Nouveau, Zink, VirtIO, LLVMpipe)"
pkgtype="source"
arch="x86_64"
libc_support="glibc"
multilib="yes"
depends="glibc gcc-libs expat zlib-ng zstd elfutils libdrm libglvnd libva wayland libx11 libxcb libxext libxshmfence libxxf86vm libxrandr libdisplay-info vulkan-loader llvm-libs spirv-tools"
makedepends="meson ninja pkgconf python python-mako python-yaml glslang llvm spirv-llvm-translator libva"
triggers="ldconfig"

source="https://archive.mesa3d.org/mesa-${pkgver}.tar.xz"
sha256="a517285df253e605b5f5cb3ed600c2b2d44540e32ce46aa118d244bec89b103d"

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --sysconfdir=/etc \
        --buildtype=release \
        -Dplatforms=x11,wayland \
        -Dgallium-drivers=llvmpipe,softpipe,virgl,radeonsi,iris,crocus,nouveau,zink \
        -Dvulkan-drivers=amd,intel,intel_hasvk \
        -Dintel-rt=disabled \
        -Damd-use-llvm=false \
        -Dglvnd=enabled \
        -Degl=enabled \
        -Dgbm=enabled \
        -Dglx=dri \
        -Dgles1=disabled \
        -Dgles2=enabled \
        -Dopengl=true \
        -Dllvm=enabled \
        -Dshared-llvm=enabled \
        -Ddraw-use-llvm=true \
        -Dmesa-clc=enabled \
        -Dinstall-mesa-clc=true \
        -Dinstall-precomp-compiler=true \
        -Dgallium-va=enabled \
        -Dspirv-tools=enabled \
        -Dlibunwind=disabled \
        -Dlmsensors=disabled \
        -Dvalgrind=disabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    rm -rf "$WORKDIR/clc-tools"
    mkdir -p "$WORKDIR/clc-tools"
    if [ -x "$PKGDIR/usr/bin/mesa_clc" ]; then
        mv "$PKGDIR/usr/bin/mesa_clc" "$WORKDIR/clc-tools/"
    fi
    if [ -x "$PKGDIR/usr/bin/vtn_bindgen2" ]; then
        mv "$PKGDIR/usr/bin/vtn_bindgen2" "$WORKDIR/clc-tools/"
    fi
    rmdir "$PKGDIR/usr/bin" 2>/dev/null || true
}

build_32() {
    rm -rf build32
    PATH="$WORKDIR/clc-tools:$PATH" \
    CC="${CC:-gcc} -m32" CXX="${CXX:-g++} -m32" \
    CFLAGS="$CFLAGS_32" CXXFLAGS="$CFLAGS_32" LDFLAGS="$LDFLAGS_COMMON" \
    PKG_CONFIG_LIBDIR="/usr/lib32/pkgconfig" \
    meson setup build32 \
        --prefix=/usr \
        --libdir=lib32 \
        --sysconfdir=/etc \
        --buildtype=release \
        -Dplatforms=x11,wayland \
        -Dgallium-drivers=softpipe,virgl,radeonsi,iris,crocus,nouveau,zink \
        -Dvulkan-drivers=amd,intel,intel_hasvk \
        -Dintel-rt=disabled \
        -Damd-use-llvm=false \
        -Dglvnd=enabled \
        -Degl=enabled \
        -Dgbm=enabled \
        -Dglx=dri \
        -Dgles1=disabled \
        -Dgles2=enabled \
        -Dopengl=true \
        -Dllvm=disabled \
        -Ddraw-use-llvm=false \
        -Dmesa-clc=system \
        -Dgallium-va=disabled \
        -Dspirv-tools=disabled \
        -Dlibunwind=disabled \
        -Dlmsensors=disabled \
        -Dvalgrind=disabled
    PATH="$WORKDIR/clc-tools:$PATH" meson compile -C build32 -j"$BUILD_JOBS"
}

package_32() {
    DESTDIR="$PKGDIR" meson install -C build32
    rm -rf "$PKGDIR/usr/include" "$PKGDIR/usr/share"
}
